extends Node
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")

## Sinkron multiplayer dalam level:
## - Hantar posisi pemain tempatan ke server.
## - Papar pemain lain sebagai nod Astro2 tanpa kamera dan tanpa kawalan.
## - Papar meteorit dan objek dunia lain daripada snapshot server.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const METEOR_SCENE := preload("res://scene/meteorite/meteoritecluster.tscn")
const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")
const KESAN_TELEPORT := preload("res://scene/level_3/build_system/doorway/KesanTeleport.gd")
const HUSK_SCENE := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER_SCENE := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOSS_SCENE := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const KONSOL_SCENE := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.tscn")
const LEBAH_SCENE := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const SENGAT_RATU_SCENE := preload("res://scene/Mob/Lebah/SengatRatu.tscn")
const FISH_SCENE := preload("res://scene/GalaxyFish/GalaxyFish.tscn")
const MAYAT_GALAXY_SCENE := preload("res://scene/Mob/MayatGalaxyFish.tscn")
const PIRANHA_SCENE := preload("res://scene/Mob/Piranha/Piranha.tscn")
const PUTTER_SCENE := preload("res://scene/Mob/PutterFish/PutterFish.tscn")
const SEMUT_WORKER_SCENE := preload("res://scene/biome/koloni_ant/semut_worker.tscn")
const SEMUT_SOLDIER_SCENE := preload("res://scene/biome/koloni_ant/semut_soldier.tscn")
const LENDIR_HUSK_SCENE := preload("res://scene/Mob/HuskLurker/Lendir.tscn")
const LENDIR_RAIDER_SCENE := preload("res://scene/Mob/HuskLurkerRaider/LendirRaider.tscn")
const LENDIR_BOSS_SCENE := preload("res://scene/Mob/AquaHuskMiniBoss/LendirBoss.tscn")
const DRONE_SCENES := [
	preload("res://scene/WeaponAttachment/Drone/DroneRingan.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneSederhana.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneBerat.tscn"),
]
const DRONE_BULLET_SCENES := [
	preload("res://scene/WeaponAttachment/Drone/DroneBulletRingan.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneBulletSederhana.tscn"),
	preload("res://scene/WeaponAttachment/Drone/DroneBulletBerat.tscn"),
]
## Pergerakan pemain jauh (px sesaat) yang dianggap "sedang bergerak" untuk
## api jetpack. State angkasa laju maksimum 50 px/s; nilai ini di bawahnya.
const JARAK_BERGERAK_JAUH := 1.2
const KAPAL_LOMBONG_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const KAPAL_KECIL_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const BEG_BARANG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const SHIP_BULLET_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipBullet.tscn")
const SKRIP_KESAN_CAS := preload("res://scene/astro/ChargeEffect.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ProfilPemainRef := preload("res://scene/ui/ProfilPemain.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
## Panggil fungsi static NetworkManager melalui skrip (elak panggil static pada
## instance autoload).
const SkripNetwork := preload("res://NetworkManager.gd")
const TURRET_BULLET_SCENE := preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const GUN_BULLET_SCENE := preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const JARAK_HANTAR := 0.05
## Jarak sentuh pemain dengan mayat GalaxyFish (sama dengan server).
const JARAK_HARVEST_MAYAT := 24.0
## Kesan kilat meteorit cermin (warna putih sekejap) bila pemain lain melombong.
const WARNA_KILAT_METEORIT := Color(1.8, 1.8, 1.8)
const MASA_KILAT_METEORIT := 0.09
## Label nama rapat di atas kepala karakter pemain (diri sendiri dan pemain
## jauh), dalam BaseState dan AngkasaState. Label ikut badan pemain sahaja;
## tiada logik elak/geser, jadi label bertindih kalau pemain rapat.
## Offset diukur daripada sprite sebenar (PNG + transform astro2.tscn):
## SpriteBase (Image_829, hframes 4, skala 0.05, offset (17,-1)) tepi atas kepala
## ≈ -5.4 px; SpriteAngkasa (Image_701, skala 0.03) tepi atas ≈ -8.7 px.
## Angkasa tambah 4 px: label duduk 1 px di atas tepi kepala sprite.
const JARAK_LABEL_NAMA := 5.0
const SAIZ_FON_NAMA := 8
const NAMA_MAKS := 16
## Label nama mesti di atas plan/preview hijau perabot (z_index 100) dan
## semua objek dunia lain, tetapi masih di bawah CanvasLayer UI.
const Z_INDEX_LABEL_NAMA := 105
## Label nama: id pemain -> Label (id "" untuk pemain tempatan).
var _label_nama: Dictionary = {}
var _nama_pemain: Dictionary = {} # id -> nama (daripada server, atau nama bot)
## Templat partikel percikan api meteorit.
var _percikan_meteorit: CPUParticles2D = null

var _pemain_jauh: Dictionary = {} # id -> Node2D
var _posisi_sasaran: Dictionary = {} # id -> Vector2
var _state_jauh: Dictionary = {} # id -> "base" / "angkasa"
var _putaran_jauh: Dictionary = {} # id -> {rot, rot_visual}
var _lombong_jauh: Dictionary = {} # id -> {hidup, menyentuh, warna, warna_alur, meteorit, ...}
var _bergerak_jauh: Dictionary = {} # id -> bool (pemain jauh sedang bergerak)
var _pos_terakhir_jauh: Dictionary = {} # id -> Vector2 (jejak kedudukan untuk gerak)
var _sasaran_meteorit_jauh: Dictionary = {} # id -> id_server meteorit yang dilombong
var _kapal_jauh: Dictionary = {} # id -> Node2D (kapal lombong cermin)
var _dalam_kapal_jauh: Dictionary = {} # id -> bool (pemain jauh dalam kapal)
var _lapisan_jauh: Dictionary = {} # id -> int (ID lapisan kawasan pemain jauh)
var _perisai_jauh: Dictionary = {} # id -> int (bilangan Magnetic Shield rasmi)
var _status_jauh: Dictionary = {} # id -> {hunger, thirsty} rasmi server
var _cas_jauh: Dictionary = {} # id -> bool (sedang dicas di Charging Station)
var _aurora_jauh: Dictionary = {} # id -> int (topeng Aurora dipakai pemain jauh)
var _peralatan_jauh: Dictionary = {} # id -> {slot: id_item} equipment pemain jauh
var _tool_weapon_jauh: Dictionary = {} # id -> {left_hand/right_hand/drone: id_item} pemain jauh
var _tool_weapon_upgrade_jauh: Dictionary = {} # id -> {slot: {lamp, upgrade_dura}} pemain jauh
var _tool_weapon_dura_jauh: Dictionary = {} # id -> {slot: durability} pemain jauh
var _senjata_aktif_jauh: Dictionary = {} # id -> id senjata aktif di tangan ("" = tiada)
var _mati_jauh: Dictionary = {} # id -> bool (pemain jauh dalam state mati)
var _jantina_jauh: Dictionary = {} # id -> "lelaki"/"perempuan" (lalai lelaki)
var _kepala_jauh: Dictionary = {} # id -> 81..90 (lalai 87)
var _gaya_rambut_jauh: Dictionary = {} # id -> style berlapis (jika ada)
var _warna_kulit_jauh: Dictionary = {} # id -> indeks warna kulit
var _warna_rambut_jauh: Dictionary = {} # id -> indeks warna rambut
var _kesan_kerosakan_tertunda: Dictionary = {} # id -> Array data kesan
var _kapal_server: Dictionary = {} # id_server -> Node2D (kapal authoritatif server)
var _kapal_hapus_id: Dictionary = {} # id_server -> true (sudah discrap; abaikan snapshot lewat)
var _beg_server: Dictionary = {} # id_server -> Node2D (BegBarang authoritatif server)
var _lendir_mp: Dictionary = {} # id_server -> Node2D (visual lendir musuh)
var _sengat_ratu: Dictionary = {} # id_server -> Node2D (visual sengat jauh ratu)
var _musuh: Dictionary = {} # id_server -> Node2D
var _pemain_tempatan_dikecualikan: Node2D = null
var _dron_pemain: Dictionary = {} # id_pemain -> Node2D
var _dron_pending: Dictionary = {} # id_pemain -> index (sebelum pemain wujud)
var _peluru_dron: Dictionary = {} # pid -> Node2D (peluru visual dikawal server)
var _peluru_ship: Dictionary = {} # pid -> Node2D (peluru rail gun kapal dari server)
var _peluru_turret: Dictionary = {} # pid -> Node2D (peluru visual turret dari server)
var _sarang_server: Dictionary = {} # id_sarang_server -> SarangLebah tempatan (visual + state)
var _sentuh_sarang: Dictionary = {} # id_sarang_server -> masa seterusnya boleh minta (saat)
var _sentuh_konsol: Dictionary = {} # id_konsol -> masa seterusnya boleh minta (saat)
var _musuh_sasaran: Dictionary = {} # id_server -> {pos, rot, hp}
var _musuh_aktif: Dictionary = {} # id_server -> true (ada dalam snapshot terkini)
var _musuh_mati: Dictionary = {} # id_server -> {selesai: bool} (ikan main animasi mati)
## Kiraan frame musuh hilang dari snapshot; buang hanya selepas 6 frame
## untuk elak pop bila culling/paket hilang.
var _musuh_hilang_frame: Dictionary = {}
var _spawn_musuh_tertunda: Array = [] # id_server yang menunggu giliran spawn
var _spawn_musuh_dalam_baris: Dictionary = {} # id_server -> true
var _ikan_mati_tertunda: Dictionary = {} # id_server -> data peristiwa mula mati
var _mayat_server: Dictionary = {} # id_mayat_server -> Node2D cermin mayat
var _sentuh_mayat: Dictionary = {} # id_mayat_server -> masa seterusnya boleh minta (saat)
var _bekas_musuh: Node2D = null
var _meteorit: Dictionary = {} # id_server -> Node2D
var _meteorit_sasaran: Dictionary = {} # id_server -> {pos, rot, hp}
var _bekas_meteorit: Node2D = null
var _konsol_server: Dictionary = {} # id_konsol -> Node2D cermin konsol server
var _bekas_konsol: Node2D = null
var _masa_hantar := 0.0
var _senjata_aktif_dihantar: String = ""
var _tool_weapon_dihantar: Dictionary = {}
## Rev equipment/durability rasmi server yang terakhir diterima klien.
var _equip_rev: int = 0
## Lokasi tersimpan (daripada init) belum dipakai pada pemain tempatan.
var _pos_tersimpan_dipaka := false
## Permintaan grid awal sudah dihantar untuk dunia ini.
var _grid_awal_diminta := false
## Inventori tersimpan (daripada init server) sudah diisi ke beg pemain.
var _inventori_tersimpan_dipaka := false
## Server sudah hantar "init" (termasuk inventori, walaupun kosong) untuk sesi ini.
var _init_diterima := false
## Penghalang semasa kita sendiri ubah beg (tambah dari drop / pulihkan).
var _mengemas_kini_inventori := false
## HP dan tenaga pemain tempatan sudah dipasang mod rangkaian (server-side).
var _vital_dipaka := false
## Selepas join semula/reconnect/resume/snapshot, entiti dipaksa terus ke
## posisi terkini tanpa lerp/catch-up sehingga masa unix ini.
var _snap_entiti_sehingga := 0.0
const MASA_SNAP_ENTITI := 1.5
## Sasaran yang melompat lebih jauh daripada ini terus di-snap, bukan lerp.
const JARAK_SNAP_ENTITI := 120.0
## Had spawn musuh baharu setiap bingkai. Memasuki kawasan ramai musuh
## (contoh biome lebah: 26 lebah) tidak lagi mencipta semua nod dalam satu
## bingkai yang membekukan main thread dan menaikkan bacaan ping.
const SPAWN_MUSUH_MAKS_BINGKAI := 3
const SPAWN_MUSUH_BAJET_USEC := 3000
## Culling klien: dalam lingkungan ini (liputan skrin pada zoom minimum 0.4)
## objek diproses kadar penuh. Di luar lingkungan, paparan dikemas kini jarang
## (0.5 s) atau serta-merta bila pemain menghampiri. Keadaan server tidak diubah.
const JARAK_PAPARAN_PENUH := 720.0
const SELANG_PAPARAN_JAUH := 0.2
const JENIS_STATE_CULL := ["factory_state", "smelter_state", "fabricator_state", "kitchen_state", "storage_state", "research_state"]

# Kaunter kerja klien untuk mengukur pengurangan apply snapshot/objek.
var _metrik_snapshot := 0
var _metrik_item := 0
var _metrik_apply := 0
var _metrik_langkau := 0
var _metrik_langkau_sama := 0
var _metrik_langkau_jauh := 0
var _metrik_frame := 0
var _metrik_frame_langkau := 0

# Sela semakan semula jarak muzik lawan mob cermin MP (saat).
const SELA_SEMAK_MUSIK_MUSUH := 0.15
var _masa_semak_musik_musuh := 0.0

# Rujukan pemain tempatan untuk culling jarak (dikemas kini setiap fizik).
var _pos_cull := Vector2.ZERO
var _ada_pos_cull := false
var _nod_pemain_cull: Node2D = null

# Tanda snapshot/keadaan terakhir untuk elak apply semula yang sama.
var _kapal_item_terakhir: Dictionary = {}
var _kapal_tertunda: Dictionary = {}
var _kesan_state_terakhir: Dictionary = {}
var _kesan_state_tertunda: Dictionary = {}
var _sarang_terakhir: Variant = null
var _mayat_state_terakhir: Dictionary = {}
var _power_payload_terakhir: Variant = null
var _turret_state_sig: Dictionary = {}
var _turret_state_tertunda: Dictionary = {}
var _paksa_apply_kesan: Dictionary = {}
var _masa_papar_jauh: Dictionary = {}

func _ready() -> void:
	add_to_group("MultiplayerWorld")
	NetworkManager.world_update.connect(_on_world_update)
	NetworkManager.dunia_update.connect(_on_dunia_update)
	NetworkManager.kesan_update.connect(_on_kesan_update)
	NetworkManager.musuh_update.connect(_on_musuh_update)
	NetworkManager.kapal_update.connect(_on_kapal_update)
	NetworkManager.beg_update.connect(_on_beg_update)
	NetworkManager.drone_state_update.connect(_on_drone_state_update)
	NetworkManager.drop_update.connect(_on_drop_update)
	NetworkManager.inventori_update.connect(_on_inventori_update)
	NetworkManager.smelter_update.connect(_on_smelter_update)
	NetworkManager.init_received.connect(_on_init_diterima)
	NetworkManager.terputus.connect(_on_terputus)
	NetworkManager.vital_update.connect(_on_vital_update)
	NetworkManager.grid_update.connect(_on_grid_update)
	NetworkManager.power_update.connect(_on_power_update)
	NetworkManager.ralat_server.connect(_on_ralat_server)
	# Sambung signal snapshot binaan on-demand.
	if not NetworkManager.snapshot_binaan_update.is_connected(_on_snapshot_binaan):
		NetworkManager.snapshot_binaan_update.connect(_on_snapshot_binaan)
	# Reset registry kuasa klien supaya nod lama (termasuk queued) tidak kekal.
	var _pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
	if _pg != null and _pg.has_method("reset"):
		_pg.reset()
	# Jika init sudah tiba sebelum _ready, buang state lama; snapshot penuh
	# dihantar server terus masa join dan dipulihkan di bawah bila sudah tiba.
	if bool(NetworkManager.get("init_diterima")):
		_bersihkan_state_server_klien()
	var inv := get_node_or_null("/root/InventoryManager")
	if inv != null and inv.has_signal("inventory_dikemaskini"):
		inv.connect("inventory_dikemaskini", _on_inventori_berubah)
	# init mungkin sudah tiba sebelum _ready (signal init_received terlepas):
	# semak penanda NetworkManager terus dan pulihkan beg/lokasi sekarang.
	_semak_init_dari_penanda()
	_minta_grid_awal()
	_pakai_inventori_tersimpan()
	_pakai_vital()
	_pakai_grid(_dalam_snap_entiti())
	_pakai_power()
	# Jika snapshot binaan sudah tiba sebelum _ready, pulihkan sekarang.
	if NetworkManager.snapshot_binaan_tersimpan.size() > 0:
		_on_snapshot_binaan(NetworkManager.snapshot_binaan_tersimpan)
	# Bug 002-6: senarai beg awal mungkin tiba sebelum level siap; pulihkan
	# supaya semua pemain (termasuk yang join lewat) nampak beg sedia ada.
	if not NetworkManager.beg_tersimpan.is_empty():
		_on_beg_update(NetworkManager.beg_tersimpan)

func _exit_tree() -> void:
	# Keluar MP/logout: jangan tinggalkan kumpulan muzik lawan atau muzik
	# yang masih berbunyi selepas dunia MP dibuang.
	_bersihkan_kumpulan_muzik_musuh()
	_hentikan_muzik_lawan_mp()

func _notification(what: int) -> void:
	# App kembali dari latar belakang: posisi sasaran mungkin sudah jauh
	# berubah. Snap terus, jangan gelek dari posisi lama.
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if NetworkManager.aktif:
			_mula_snap_entiti()

## Pulihkan penanda init daripada NetworkManager bila signal init_received
## terlepas (mesej init diproses sebelum _ready). Ini yang menyebabkan beg
## kosong sehingga mine pertama.
func _semak_init_dari_penanda() -> void:
	if not NetworkManager.aktif:
		return
	var penanda: bool = bool(NetworkManager.get("init_diterima"))
	if not penanda:
		return
	if not _init_diterima:
		_init_diterima = true
		# Signal terlepas: reset flag supaya beg diisi semula daripada inventori
		# server (termasuk login semula). Tiada pendua: beg diganti.
		_inventori_tersimpan_dipaka = false
		_pos_tersimpan_dipaka = false
		_vital_dipaka = false
		# Init terlepas: bersihkan entiti lama; snapshot penuh datang dari server.
		_bersihkan_entiti_server_klien()
		_mula_snap_entiti()
		_bersihkan_state_server_klien()
		_pakai_grid(true)

func _physics_process(delta: float) -> void:
	_kemas_kini_pos_cull()
	_kemas_kini_mask_pemain_tempatan()
	_proses_kapal_tertunda()
	_proses_kesan_state_tertunda()
	_proses_turret_state_tertunda()
	_pakai_pos_tersimpan()
	_pakai_inventori_tersimpan()
	_pakai_vital()
	_hantar_posisi_sendiri(delta)
	_kemas_kini_harvest_mayat()
	_kemas_kini_harvest_sarang()
	_kemas_kini_harvest_konsol()
	_gerakkan_pemain_jauh(delta)
	_gerakkan_meteorit(delta)
	_proses_spawn_musuh_tertunda()
	_gerakkan_musuh(delta)
	_kemas_kini_muzik_musuh(delta)
	# Buang musuh yang hilang dari snapshot selepas beberapa frame (elak pop).
	for id in _musuh_hilang_frame.keys().duplicate():
		if _musuh_mati.has(id) and not bool(_musuh_mati[id].get("selesai", false)):
			continue
		_musuh_hilang_frame[id] = int(_musuh_hilang_frame[id]) + 1
		if int(_musuh_hilang_frame[id]) >= 6 and _musuh.has(id):
			_musuh_hilang_frame.erase(id)
			_buang_musuh(id)
	_kemas_kini_musuh_mati()
	_kemas_kini_kesan_meteorit(delta)

func _process(_delta: float) -> void:
	# Label nama dikemas kini sebelum render supaya ikut posisi terkini
	# (termasuk interpolasi pemain jauh) dan kurangkan gegaran.
	_kemas_kini_semua_label_nama()

# ==========================================================
# LABEL NAMA PEMAIN
# Reka bentuk label mirip HUD: latar gelap lut sinar dengan bingkai biru
# neon. Label ialah Node2D berasingan dalam Y_Sort_Container, bukan anak
# pemain, jadi rupa, skala dan fizik karakter tidak berubah. Kedudukan
# dikemas kini setiap bingkai fizik dan label bertindih dielak.
# ==========================================================
## Nama bersih untuk label. Kosong atau terlalu panjang jadi "Player".
func _nama_bersih(nilai: String) -> String:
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
	if teks.length() > NAMA_MAKS:
		teks = teks.substr(0, NAMA_MAKS).strip_edges()
	if teks == "":
		return "Player"
	return teks

func _dapat_label_nama(id: String) -> Label:
	var lbl = _label_nama.get(id)
	if lbl != null and is_instance_valid(lbl):
		return lbl
	var lbl_baru := Label.new()
	lbl_baru.name = "LabelNama_%s" % (id if id != "" else "tempatan")
	lbl_baru.z_index = Z_INDEX_LABEL_NAMA
	LapisanPanelUI.daftar_popup(lbl_baru)
	# Label menjadi anak pemain (bukan top-level), jadi transform ikut pemain.
	lbl_baru.top_level = false
	lbl_baru.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_baru.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_baru.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Saiz sendiri ikut teks; tidak mengambil ruang klik.
	lbl_baru.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl_baru.offset_left = 0.0
	lbl_baru.offset_top = 0.0
	lbl_baru.offset_right = 0.0
	lbl_baru.offset_bottom = 0.0
	# Teks ringkas: elak nama berganda terlalu panjang di skrin kecil.
	lbl_baru.add_theme_font_size_override("font_size", SAIZ_FON_NAMA)
	lbl_baru.add_theme_color_override("font_color", Color(0.86, 0.97, 1.0, 1.0))
	lbl_baru.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	lbl_baru.add_theme_constant_override("shadow_offset_x", 1)
	lbl_baru.add_theme_constant_override("shadow_offset_y", 1)
	# Tiada kotak/latar: hanya teks. Bayang teks kekal untuk kejelasan bacaan.
	lbl_baru.top_level = false
	lbl_baru.z_as_relative = false
	_label_nama[id] = lbl_baru
	return lbl_baru

## Tetapkan teks label (hanya bila berubah).
func _tetapkan_label_nama(id: String, nama_mentah: String) -> void:
	var nama := _nama_bersih(nama_mentah)
	var lbl := _dapat_label_nama(id)
	if lbl.text != nama:
		lbl.text = nama
		lbl.reset_size()

## Label nama kekal dipaparkan walaupun pemain sedang menaiki kapal atau
## dalam state angkasa (badan pemain disembunyikan oleh kapal/state, tetapi
## posisi pemain masih diikut dan nama mesti nampak untuk semua klien).
## Diri sendiri: nama daripada NetworkManager (nama yang dihantar masa join).
func _kemas_kini_label_sendiri() -> void:
	var pemain := _pemain_tempatan()
	if pemain == null or not is_instance_valid(pemain):
		_buang_label_nama("")
		return
	_tetapkan_label_nama("", str(NetworkManager.get("nama")))
	_label_untuk("", pemain)

## Label untuk satu pemain jauh.
func _kemas_kini_label_jauh(id: String) -> void:
	var nod = _pemain_jauh.get(id)
	if nod == null or not is_instance_valid(nod):
		_buang_label_nama(id)
		return
	_tetapkan_label_nama(id, str(_nama_pemain.get(id, "")))
	_label_untuk(id, nod)

func _buang_label_nama(id: String) -> void:
	var lbl = _label_nama.get(id)
	if lbl != null and is_instance_valid(lbl):
		lbl.queue_free()
	_label_nama.erase(id)

## Kemas kini semua label nama. Tiada elak/geser: label sentiasa tepat di
## atas kepala karakter sendiri, jadi tidak bergerak-gerak.
func _kemas_kini_semua_label_nama() -> void:
	_kemas_kini_label_sendiri()
	for id in _pemain_jauh.keys():
		var id_s := str(id)
		var nod = _pemain_jauh[id]
		if nod != null and is_instance_valid(nod):
			if not _boleh_papar_jauh(_kunci_jauh(KUNCI_JAUH_LABEL, id_s), nod.global_position):
				_metrik_frame_langkau += 1
				continue
		_kemas_kini_label_jauh(id_s)
	# Bersihkan label pemain yang sudah tiada.
	for id in _label_nama.keys():
		var id_s := str(id)
		if id_s == "":
			continue
		if not _pemain_jauh.has(id_s) or not is_instance_valid(_pemain_jauh[id_s]):
			_buang_label_nama(id_s)

## Letak label tepat di atas kepala pemain, mengikut state semasa (base atau
## angkasa). Tiada kiraan tindihan, jadi posisi label stabil.
func _label_untuk(id: String, pemain: Node2D) -> void:
	var lbl = _label_nama.get(id)
	if lbl == null or not is_instance_valid(lbl):
		return
	# Saiz label hanya dikemas kini bila teks berubah (bukan tiap bingkai).
	var saiz: Vector2 = lbl.size
	if saiz.x <= 0.0:
		lbl.reset_size()
		saiz = lbl.size
	var angkasa: bool = (str(_state_jauh.get(id, "base")) == "angkasa") if id != "" else (_state_pemain(pemain) == "angkasa")
	var atas := JARAK_LABEL_NAMA + (3.0 if angkasa else 0.0)
	# Bila pemain disembunyikan (dalam kapal), pasang label sebagai anak
	# kapal supaya ikut gerakan kapal yang licin (tak bergegar). Teks
	# kekal tegak dengan lawan putaran kapal.
	var pemain_tersembunyi := not pemain.is_visible_in_tree()
	if pemain_tersembunyi:
		var kapal := _kapal_dipandu_untuk_label(id)
		if kapal != null and is_instance_valid(kapal):
			if lbl.get_parent() != kapal:
				if lbl.get_parent() != null:
					lbl.get_parent().remove_child(lbl)
				kapal.add_child(lbl)
			lbl.top_level = false
			lbl.position = Vector2(-saiz.x * 0.5, -atas - saiz.y)
			lbl.rotation = -kapal.global_rotation
			var gs_kapal := kapal.global_scale
			lbl.scale = Vector2(signf(gs_kapal.x) if absf(gs_kapal.x) > 0.001 else 1.0, signf(gs_kapal.y) if absf(gs_kapal.y) > 0.001 else 1.0)
			LapisanPanelUI.papar(lbl, true)
			return
		# Fallback: kalau kapal tak jumpa, guna posisi kapal/player dalam dunia.
		if lbl.get_parent() != null and lbl.get_parent() != get_parent():
			lbl.get_parent().remove_child(lbl)
			get_parent().add_child(lbl)
		lbl.top_level = true
		var world_anchor := Vector2(pemain.global_position.x - saiz.x * 0.5, pemain.global_position.y - atas - saiz.y)
		var canvas_tf: Transform2D = get_viewport().get_canvas_transform()
		var pos_skrin := (canvas_tf * world_anchor).round()
		var pos_baru_global: Vector2 = canvas_tf.affine_inverse() * pos_skrin
		lbl.rotation = 0.0
		lbl.scale = Vector2.ONE
		if lbl.global_position != pos_baru_global:
			lbl.global_position = pos_baru_global
		LapisanPanelUI.papar(lbl, true)
		return
	# Mod biasa: label anak pemain supaya ikut transform pemain setiap bingkai.
	lbl.visible = true
	lbl.top_level = false
	if lbl.get_parent() != pemain:
		if lbl.get_parent() != null:
			lbl.get_parent().remove_child(lbl)
		pemain.add_child(lbl)
	var pos_baru := Vector2(-saiz.x * 0.5, -atas - saiz.y)
	if lbl.position != pos_baru:
		lbl.position = pos_baru
	# Teks kekal tegak: lawan putaran sahaja. Skala ikut pemain (saiz
	# kekal seimbang dengan badan) tetapi jangan terbalik jika pemain di-flip.
	lbl.rotation = -pemain.global_rotation
	var gs_pemain := pemain.global_scale
	lbl.scale = Vector2(signf(gs_pemain.x) if absf(gs_pemain.x) > 0.001 else 1.0, signf(gs_pemain.y) if absf(gs_pemain.y) > 0.001 else 1.0)

# ==========================================================
# CULLING & METRIK KLIEN
# ==========================================================
func _kemas_kini_pos_cull() -> void:
	if _nod_pemain_cull != null and is_instance_valid(_nod_pemain_cull):
		_pos_cull = _nod_pemain_cull.global_position
		_ada_pos_cull = true
		return
	var p := _pemain_tempatan()
	if p != null and is_instance_valid(p):
		_nod_pemain_cull = p
		_pos_cull = p.global_position
		_ada_pos_cull = true
	else:
		_nod_pemain_cull = null
		_ada_pos_cull = false

func _jarak_ke_pemain(pos: Vector2) -> float:
	if _nod_pemain_cull != null and is_instance_valid(_nod_pemain_cull):
		_pos_cull = _nod_pemain_cull.global_position
		_ada_pos_cull = true
		return _pos_cull.distance_to(pos)
	if not _ada_pos_cull:
		var p := _pemain_tempatan()
		if p == null or not is_instance_valid(p):
			return 0.0
		_nod_pemain_cull = p
		_pos_cull = p.global_position
		_ada_pos_cull = true
	return _pos_cull.distance_to(pos)

func _objek_dekat(pos: Vector2) -> bool:
	return _jarak_ke_pemain(pos) <= JARAK_PAPARAN_PENUH

## Benar bila objek jauh boleh dipapar semula (jatah 0.5 s) atau objek dekat.
const KUNCI_JAUH_LABEL := 1
const KUNCI_JAUH_PEMAIN := 2
const KUNCI_JAUH_MUSUH := 3
const KUNCI_JAUH_METEORIT := 4

## Kunci integer untuk jatah paparan jauh (elak bina string setiap tick).
func _kunci_jauh(jenis: int, id: String) -> int:
	return (jenis << 24) | (id.to_int() & 0xFFFFFF)

func _boleh_papar_jauh(kunci, pos: Vector2) -> bool:
	if _objek_dekat(pos):
		return true
	var sekarang := Time.get_ticks_msec()
	var bila := int(_masa_papar_jauh.get(kunci, -1))
	if sekarang >= bila:
		_masa_papar_jauh[kunci] = sekarang + int(SELANG_PAPARAN_JAUH * 1000.0)
		return true
	return false

func _catat_snapshot() -> void:
	_metrik_snapshot += 1

func _catat_item(diaplikasi: bool, jauh: bool = false, sama: bool = false) -> void:
	_metrik_item += 1
	if diaplikasi:
		_metrik_apply += 1
	else:
		_metrik_langkau += 1
		if sama:
			_metrik_langkau_sama += 1
		if jauh:
			_metrik_langkau_jauh += 1

## Kaunter untuk ujian/ukur kerja klien. Tiada kesan pada gameplay.
func metrik_klien() -> Dictionary:
	return {
		"snapshot": _metrik_snapshot,
		"item": _metrik_item,
		"apply": _metrik_apply,
		"langkau": _metrik_langkau,
		"langkau_sama": _metrik_langkau_sama,
		"langkau_jauh": _metrik_langkau_jauh,
		"frame": _metrik_frame,
		"frame_langkau": _metrik_frame_langkau,
	}

func reset_metrik_klien() -> void:
	_metrik_snapshot = 0
	_metrik_item = 0
	_metrik_apply = 0
	_metrik_langkau = 0
	_metrik_langkau_sama = 0
	_metrik_langkau_jauh = 0
	_metrik_frame = 0
	_metrik_frame_langkau = 0

## Pemain dalam kapal (termasuk bot yang keluar dari kumpulan DalamKapal
## untuk mode berjalan kaki).
func _dalam_kapal(pemain: Node2D) -> bool:
	return pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))

## Cari node kapal yang sedang dipandu pemain (untuk letak label nama).
func _kapal_dipandu_untuk_label(id: String) -> Node2D:
	if id == "":
		for kapal in get_tree().get_nodes_in_group("Spaceship"):
			if not is_instance_valid(kapal) or kapal.get_meta("dari_server", false):
				continue
			if kapal.has_method("dipandu") and bool(kapal.call("dipandu")):
				return kapal as Node2D
		return null
	# Pemain jauh: kapal cermin (mod bukan server-ship).
	var kapal_cermin = _kapal_jauh.get(id, null)
	if kapal_cermin != null and is_instance_valid(kapal_cermin) and kapal_cermin is Node2D:
		return kapal_cermin as Node2D
	# Pemain jauh: kapal server yang penunggangnya id ini.
	for kid in _kapal_server.keys():
		var k = _kapal_server[kid]
		if k == null or not is_instance_valid(k) or not (k is Node2D):
			continue
		if str(k.get_meta("penunggang_id", "")) == id:
			return k as Node2D
	return null

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			return p
	return null

## Multiplayer: pemain tempatan mesti pejal terhadap pemain jauh (lapisan 1).
## Hanya ditambah bila badan sedang aktif (bukan dalam kapal/mati). Topeng
## asal singleplayer (154, tiada lapisan 1) tidak diubah.
func _kemas_kini_mask_pemain_tempatan() -> void:
	var pemain := _pemain_tempatan()
	# Pemain tempatan juga mesti menembusi semua cermin mob (SP & MP sama).
	if pemain != _pemain_tempatan_dikecualikan:
		_pemain_tempatan_dikecualikan = pemain
		if pemain != null:
			_kecualikan_mob_pemain(pemain)
	if pemain == null or not (pemain is CharacterBody2D):
		return
	var badan := pemain as CharacterBody2D
	if (badan.collision_layer & 1) != 0 and (badan.collision_mask & 1) == 0:
		badan.collision_mask |= 1

## Pulihkan equipment yang dipakai daripada rekod server (relog MP).
func _pakai_equipment_tersimpan(pemain: Node, data: Dictionary) -> void:
	if pemain != null and is_instance_valid(pemain):
		# Tanda model inventori baharu sebelum pulihkan slot supaya pembersihan
		# hantu (HUD/panel) tidak memadam equipment yang baru dipulihkan.
		pemain.set_meta("equip_dipindah", true)
	var data_profil: Dictionary = {}
	for k_profil in ["jantina", "nama_pemain", "gaya_rambut", "warna_kulit", "warna_rambut"]:
		if data.has(k_profil):
			data_profil[k_profil] = data[k_profil]
	if not data_profil.is_empty():
		ProfilPemainRef.pakai_ke_pemain(pemain, data_profil)
	if data.has("kepala"):
		EquipAuroraRef.set_kepala(pemain, int(data.get("kepala", 0)))
	var eq = data.get("peralatan", null)
	if typeof(eq) == TYPE_DICTIONARY and not (eq as Dictionary).is_empty():
		EquipAuroraRef.set_slot_items(pemain, eq)
	elif int(data.get("aurora", 0)) != 0:
		EquipAuroraRef.set_mask(pemain, int(data.get("aurora", 0)))
	elif data.has("peralatan") or data.has("aurora"):
		EquipAuroraRef.set_slot_items(pemain, {})
	if data.has("tool_weapon") and typeof(data.get("tool_weapon")) == TYPE_DICTIONARY:
		EquipSenjataRef.set_slot_items(pemain, data.get("tool_weapon", {}))
	if data.has("equip_rev"):
		_equip_rev = int(data.get("equip_rev", 0))
	# Pulihkan uid + upgrade dahulu sebelum durability: had durability Gun
	# (+10 setiap level) mesti sudah betul supaya nilai 110..150 tidak dipotong
	# kepada 100 semasa relog.
	if typeof(data.get("tool_weapon_uid", null)) == TYPE_DICTIONARY:
		EquipSenjataRef.pakai_uid_map(pemain, data.get("tool_weapon_uid", {}))
	if typeof(data.get("tool_weapon_upgrade", null)) == TYPE_DICTIONARY:
		EquipSenjataRef.pakai_upgrade_map(pemain, data.get("tool_weapon_upgrade", {}))
	if typeof(data.get("peralatan_uid", null)) == TYPE_DICTIONARY:
		EquipAuroraRef.pakai_uid_map(pemain, data.get("peralatan_uid", {}))
	if data.has("equip_dura"):
		DurabilityRef.pakai_equip_dura(pemain, data.get("equip_dura", {}))
	elif data.has("peralatan_dura") or data.has("tool_weapon_dura"):
		DurabilityRef.pakai_equip_dura(pemain, {
			"tool_weapon": data.get("tool_weapon_dura", {}),
			"peralatan": data.get("peralatan_dura", {}),
		})
	# Equipment MP dipulihkan daripada rekod server; unit equipped tidak lagi
	# berada dalam inventori, jadi baki non-stack dalam beg kekal kelihatan.
	pemain.set_meta("equip_dipindah", true)

## Tanda ketukan pada alat pemain supaya ayunan kapak bermula segerak dengan
## popup "+1" (satu ayunan = satu ketukan).
func _tanda_ketukan_alat(pemain: Node) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var alat = pemain.get_node_or_null("SpriteAlat")
	if alat != null and alat.has_method("tanda_ketukan"):
		alat.call("tanda_ketukan")

## Letak pemain tempatan di lokasi terakhir (x, y, state) daripada server
## sekali sahaja. Pemain baharu (tiada pos_tersimpan) kekal di default base.
## Ganti pos pemain tempatan dengan yang diminta state (exit/enter state).
## State (cth. BaseState) mungkin tetapkan semula posisi ke spawn; kita
## pulihkan posisi tersimpan selepas state diaktifkan.
func _pakai_pos_tersimpan() -> void:
	if _pos_tersimpan_dipaka:
		return
	if not bool(NetworkManager.get("pos_tersimpan_diterima")):
		# Tunggu mesej pos_tersimpan berasingan; jangan hantar pos spawn
		# ke server sebelum posisi tersimpan sampai (elak lokasi server ditimpa).
		return
	var data: Dictionary = NetworkManager.pos_tersimpan
	var profil: Dictionary = NetworkManager.profil_terpilih
	if data.is_empty():
		# Server tiada rekod lokasi untuk email ini: kekal di spawn, tetapi
		# profil karakter pilihan tetap dipakai (logik visual sama SP).
		_pos_tersimpan_dipaka = true
		var pemain_spawn := _pemain_tempatan()
		if pemain_spawn != null:
			_letak_pemain_bebas(pemain_spawn, pemain_spawn.global_position)
			if not profil.is_empty():
				_pakai_equipment_tersimpan(pemain_spawn, profil)
		return
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var nama_state := "angkasa" if str(data.get("state", "base")) == "angkasa" else "base"
	var sm = pemain.get_node_or_null("StateMachine")
	var state_baru = null
	if sm != null:
		var nama_nod := "AngkasaState" if nama_state == "angkasa" else "BaseState"
		state_baru = sm.get_node_or_null(nama_nod)
		if state_baru != null:
			if sm.get("state_sekarang") != state_baru:
				sm.call("tukar_state", state_baru)
			# Tunggu sehingga state base/angkasa benar-benar aktif sebelum
			# meletakkan pemain (state boleh reset posisi semasa masuk_state).
			if sm.get("state_sekarang") != state_baru:
				return
	# State sudah aktif: baru tandakan dipakai dan letak posisi tersimpan.
	_pos_tersimpan_dipaka = true
	var data_pakai: Dictionary = data.duplicate(true)
	for k_profil in profil.keys():
		data_pakai[k_profil] = profil[k_profil]
	_pakai_equipment_tersimpan(pemain, data_pakai)
	_samakan_sprite_state(pemain, nama_state)
	_letak_pemain_bebas(pemain, pos)
	# Animasi spawn hanya pada join pertama akaun; rejoin tanpa animasi.
	if bool(NetworkManager.get("pos_spawn_pertama")):
		_cetus_platform_spawn()
	print("[Multiplayer] Lokasi tersimpan dipakai: %s %.1f,%.1f" % [nama_state, pos.x, pos.y])

## Minta grid binaan awal hanya selepas dunia dan BuildGrid sedia. Selepas
## ini server hanya menghantar grid apabila ada perubahan.
func _minta_grid_awal() -> void:
	if _grid_awal_diminta:
		return
	if not NetworkManager.aktif or not NetworkManager.is_ready:
		return
	if not _init_diterima and not bool(NetworkManager.get("init_diterima")):
		return
	if get_parent() == null or get_parent().get_node_or_null("BuildGrid") == null:
		return
	_grid_awal_diminta = true
	NetworkManager.send({"type": "minta_grid_awal"})

## Letak pemain tempatan di posisi pulih dan pastikan kapsul tidak bertindih
## dinding/perabot/kapal. Pembetulan berlaku di klien (server abaikan dinding).
func _letak_pemain_bebas(pemain: Node2D, pos: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var platform := get_tree().get_first_node_in_group("PlatformSpawn") as Node2D
	var pos_selamat := platform.global_position if is_instance_valid(platform) else PlatformSpawn.POSISI_SPAWN
	if pemain.has_method("letak_pada_posisi_pulih"):
		pemain.call("letak_pada_posisi_pulih", pos, pos_selamat)
	else:
		pemain.global_position = pos
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO

## Animasi platform spawn/respawn (logik sama untuk SP dan MP).
func _cetus_platform_spawn() -> void:
	if not is_inside_tree():
		return
	var platform := get_tree().get_first_node_in_group("PlatformSpawn")
	if platform != null and platform.has_method("mainkan_kesan_spawn"):
		platform.call("mainkan_kesan_spawn")

## Pastikan pemain berada dalam BaseState selepas respawn.
func _tukar_pemain_ke_base(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var sm = pemain.get_node_or_null("StateMachine")
	if sm == null:
		return
	var state_base = sm.get_node_or_null("BaseState")
	if state_base == null:
		return
	if sm.get("state_sekarang") != state_base and sm.has_method("tukar_state"):
		sm.call("tukar_state", state_base)

func _hantar_posisi_sendiri(delta: float) -> void:
	_masa_hantar += delta
	var pemain := _pemain_tempatan()
	# Aktif/nyahaktif pistol dihantar serta-merta supaya gun_shot pertama tidak
	# mendahului state senjata_aktif di server.
	var senjata_kini: String = EquipSenjataRef.senjata_aktif(pemain) if pemain != null else ""
	var tool_kini: Dictionary = EquipSenjataRef.slot_items(pemain) if pemain != null else {}
	if senjata_kini != _senjata_aktif_dihantar or tool_kini != _tool_weapon_dihantar:
		_masa_hantar = JARAK_HANTAR
	if _masa_hantar < JARAK_HANTAR:
		return
	if _init_diterima and not _pos_tersimpan_dipaka:
		# Jangan hantar pos spawn ke server sebelum posisi tersimpan dipakai;
		# server menyimpan lokasi terakhir daripada mesej pos.
		return
	_masa_hantar = 0.0
	if pemain == null:
		return
	_senjata_aktif_dihantar = senjata_kini
	_tool_weapon_dihantar = tool_kini.duplicate()
	var data_pos: Dictionary = {
		"type": "pos",
		"x": pemain.global_position.x,
		"y": pemain.global_position.y,
		"rot": pemain.rotation,
		"rot_visual": _rotasi_visual(pemain),
		"state": _state_pemain(pemain),
		"bergerak": bool(pemain.velocity.length() > 4.0) if pemain is CharacterBody2D else false,
		"lombong": _keadaan_lombong_sendiri(pemain),
		"dalam_kapal": _dalam_kapal(pemain),
		"aurora": EquipAuroraRef.mask_aktif(pemain),
		"peralatan": EquipAuroraRef.slot_items(pemain),
		"tool_weapon": EquipSenjataRef.slot_items(pemain),
		"equip_rev": _equip_rev,
		"senjata_aktif": EquipSenjataRef.senjata_aktif(pemain),
		"jantina": EquipAuroraRef.jantina(pemain),
		"kepala": EquipAuroraRef.kepala(pemain),
		"id_lapisan_kawasan": LapisanRef.id_pemain(pemain),
	}
	var profil_meta: Dictionary = ProfilPemainRef.baca_meta(pemain)
	if profil_meta.has("gaya_rambut"):
		var gaya_kirim: int = ProfilPemainRef.gaya_lapisan(profil_meta.get("gaya_rambut", 0))
		if gaya_kirim != 0:
			data_pos["gaya_rambut"] = gaya_kirim
	if profil_meta.has("warna_kulit"):
		data_pos["warna_kulit"] = int(profil_meta.get("warna_kulit", 0))
	if profil_meta.has("warna_rambut"):
		data_pos["warna_rambut"] = int(profil_meta.get("warna_rambut", 0))
	NetworkManager.send(data_pos)

## Hantar permintaan harvest mayat bila pemain tempatan menyentuh mayat
## server. Ketukan pertama serta-merta, kemudian setiap sela_harvest.
## Klien hanya minta; server yang tolak baki, pilih drop dan simpan item.
## Tanda mayat yang sedang di-harvest pada pemain tempatan (kongsikan dengan
## pemain jauh MP melalui kesan mayat_harvest).
func _set_meta_harvest_tempatan(pemain: Node, mayat: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	if mayat != null:
		pemain.set_meta("mayat_harvest_aktif", mayat)
	elif pemain.has_meta("mayat_harvest_aktif"):
		pemain.remove_meta("mayat_harvest_aktif")

func _kemas_kini_harvest_mayat() -> void:
	if not NetworkManager.aktif or not NetworkManager.is_ready:
		return
	var pemain := _pemain_tempatan()
	if pemain == null or _dalam_kapal(pemain):
		_set_meta_harvest_tempatan(pemain, null)
		return
	var vital: Dictionary = NetworkManager.vital_tersimpan
	if bool(vital.get("mati", false)):
		_set_meta_harvest_tempatan(pemain, null)
		return
	if not EquipSenjataRef.boleh_aksi_tangan(pemain, "harvest"):
		_sentuh_mayat.clear()
		_set_meta_harvest_tempatan(pemain, null)
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var mayat_aktif: Node2D = null
	for id in _mayat_server.keys():
		var mayat = _mayat_server[id]
		if mayat == null or not is_instance_valid(mayat) or not (mayat is Node2D):
			_sentuh_mayat.erase(id)
			continue
		if mayat.is_queued_for_deletion():
			_sentuh_mayat.erase(id)
			continue
		# Syarat sama tepat dengan SP/mining: bentuk + margin detection +
		# arah hadap +/- 60 darjah (tiada jalan pintas jarak).
		if not BentukLombongRef.pemain_boleh_lombong(pemain, mayat as Node2D):
			_sentuh_mayat.erase(id)
			continue
		if SuluhanRef.aksi_disekat_gelap(pemain, (mayat as Node2D).global_position, mayat as Node):
			SuluhanRef.tunjuk_tolak(pemain, "harvest", (mayat as Node2D).global_position)
			_sentuh_mayat.erase(id)
			continue
		if mayat_aktif == null:
			mayat_aktif = mayat as Node2D
		var baki := 1
		if mayat.has_method("baki_harvest"):
			baki = int(mayat.call("baki_harvest"))
		if baki <= 0:
			_sentuh_mayat.erase(id)
			continue
		var sela := 1.0
		if mayat.get("sela_harvest") != null:
			sela = maxf(float(mayat.get("sela_harvest")), 0.1)
		var guna_alat: bool = EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") != ""
		sela = EquipSenjataRef.sela_aksi(sela, guna_alat)
		var bila := float(_sentuh_mayat.get(id, -1.0))
		if bila < 0.0:
			# Sentuhan pertama: hantar serta-merta.
			_sentuh_mayat[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "mayat_harvest", "id": int(id)})
		elif sekarang >= bila:
			_sentuh_mayat[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "mayat_harvest", "id": int(id)})
	_set_meta_harvest_tempatan(pemain, mayat_aktif)

## Keadaan alat lombong pemain tempatan. Pemain di dalam kapal lombong
## memakai keadaan kapal itu; pemain berjalan kaki memakai posisi badannya
## dan meteorit yang sedang disentuhnya. Pemain lain memakai nilai ini untuk
## memainkan kesan meteorit (bercahaya api, retak, bergegar).
func _keadaan_lombong_sendiri(pemain: Node2D) -> Dictionary:
	var kosong := {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "meteorit": 0, "x": 0.0, "y": 0.0, "alat": false}
	if _dalam_kapal(pemain):
		for kapal in get_tree().get_nodes_in_group("Spaceship"):
			if not is_instance_valid(kapal) or kapal.get_meta("dari_server", false):
				continue
			if not kapal.has_method("keadaan_lombong"):
				continue
			if not kapal.has_method("dipandu") or not bool(kapal.call("dipandu")):
				continue
			var k = kapal.call("keadaan_lombong")
			if typeof(k) == TYPE_DICTIONARY:
				var hasil: Dictionary = k.duplicate()
				hasil["x"] = pemain.global_position.x
				hasil["y"] = pemain.global_position.y
				return hasil
		return kosong
	# Pemain berjalan kaki di angkasa: melombong meteorit yang bersentuhan.
	if _state_pemain(pemain) != "angkasa":
		return kosong
	if not EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong"):
		return kosong
	var met := _meteorit_disentuh_pemain(pemain)
	if met == "":
		return kosong
	# Pemain berjalan kaki merosakkan 2 HP setiap ketukan (sela 1.0 s). Hanya
	# ketuk bila perlombongan aktif (sentuh atau bot menanda sedang melombong).
	if bool(pemain.get_meta("lombong_aktif", false)) or not _ada_penanda_bot(pemain):
		_ketuk_meteorit_tempatan(pemain, met)
	return {
		"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "",
		"meteorit": int(met),
		"x": pemain.global_position.x, "y": pemain.global_position.y,
		"alat": EquipSenjataRef.tangan_untuk_aksi(pemain, "lombong") != "",
	}

## Bot/pemain headless menanda dirinya sedang melombong (bukan sentuhan fizik).
func _ada_penanda_bot(pemain: Node2D) -> bool:
	return pemain.has_meta("lombong_bot")

## Pemain berjalan kaki: setiap 1 saat hantar ketukan ke server dan mainkan
## kesan kilat + gegaran serta-merta. HP cermin dan item drop datang dari
## server sahaja (mesej "dunia" dan "drop").
func _ketuk_meteorit_tempatan(pemain: Node2D, id_met: String) -> void:
	if pemain == null or not is_instance_valid(pemain) \
			or not EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong"):
		return
	var met = _meteorit.get(id_met)
	if met == null or not is_instance_valid(met):
		return
	if SuluhanRef.aksi_disekat_gelap(pemain, (met as Node2D).global_position, met as Node):
		SuluhanRef.tunjuk_tolak(pemain, "lombong", (met as Node2D).global_position)
		return
	var masa: float = Time.get_ticks_msec() / 1000.0
	var akhir: float = float(pemain.get_meta("masa_ketuk_meteorit", 0.0))
	var guna_alat: bool = EquipSenjataRef.tangan_untuk_aksi(pemain, "lombong") != ""
	var sela: float = EquipSenjataRef.sela_aksi(1.0, guna_alat)
	if masa - akhir < sela:
		return
	pemain.set_meta("masa_ketuk_meteorit", masa)
	var hp_semasa := int(met.get("hp")) if met.get("hp") != null else 10
	if hp_semasa <= 0:
		return
	# Kilat + gegaran tempatan serta-merta.
	_kilat_meteorit(id_met)
	if met.has_method("gegar_dari_kapal"):
		met.call("gegar_dari_kapal")
	# Bunyi gerudi gelung diurus LombongVisual; chime +1 datang dari "drop".
	NetworkManager.send({"type": "lombong", "id": int(id_met)})

## Id server meteorit cermin yang sedang disentuh badan pemain berjalan kaki.
## Peraturan sama dengan single player: guna bentuk poligon meteorit (bukan
## jarak pusat). Meta "sentuh_meteorit" ditetapkan oleh isyarat body_entered
## meteorit sendiri; semakan poligon di sini untuk bot/penanda tersasar.
func _jejari_badan_pemain(pemain: Node2D) -> float:
	var cs := pemain.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null and cs.shape != null:
		if cs.shape is CircleShape2D:
			return (cs.shape as CircleShape2D).radius * cs.global_scale.x
		if cs.shape is CapsuleShape2D:
			return (cs.shape as CapsuleShape2D).radius * cs.global_scale.x
	return 6.0

func _pemain_sentuh_meteorit(pemain: Node2D, met: Node2D) -> bool:
	# Syarat sama tepat dengan SP dan harvest: Drill di tangan atau tangan
	# kosong + bentuk + margin detection + arah hadap +/- 60 darjah.
	if not EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong"):
		return false
	# Meteorit cermin datang dari lapisan luar; pemain dalam TheAquaHusk tidak
	# boleh menyentuh/menolaknya melalui koordinat bertindih.
	if SuluhanRef.sasaran_lapisan_asing(pemain, met):
		return false
	if not BentukLombongRef.pemain_boleh_lombong(pemain, met):
		return false
	if SuluhanRef.aksi_disekat_gelap(pemain, met.global_position, met):
		SuluhanRef.tunjuk_tolak(pemain, "lombong", met.global_position)
		return false
	return true

func _meteorit_disentuh_pemain(pemain: Node2D) -> String:
	var jarak_terdekat: float = INF
	var terdekat := ""
	if bool(pemain.get_meta("batu_dilombong", false)):
		# Bot/pemain sedang melombong meteorit yang ditanda.
		var id_ditanda := str(pemain.get_meta("meteorit_lombong", ""))
		if id_ditanda != "":
			var met_tanda = _meteorit.get(id_ditanda)
			if met_tanda != null and is_instance_valid(met_tanda) and met_tanda is Node2D:
				if _pemain_sentuh_meteorit(pemain, met_tanda as Node2D):
					return id_ditanda
	var id_sentuh := str(pemain.get_meta("sentuh_meteorit", ""))
	if id_sentuh != "":
		var met_sentuh = _meteorit.get(id_sentuh)
		if met_sentuh != null and is_instance_valid(met_sentuh) and met_sentuh is Node2D:
			if _pemain_sentuh_meteorit(pemain, met_sentuh as Node2D):
				return id_sentuh
	for id in _meteorit.keys():
		var met = _meteorit[id]
		if met == null or not is_instance_valid(met) or not (met is Node2D):
			continue
		if not _pemain_sentuh_meteorit(pemain, met as Node2D):
			continue
		var pos := (met as Node2D).global_position
		var d: float = pemain.global_position.distance_to(pos)
		if d < jarak_terdekat:
			jarak_terdekat = d
			terdekat = id
	return terdekat

## Rotasi sprite yang sedang kelihatan (SpriteBase di pangkalan, SpriteAngkasa
## di angkasa) supaya pemain lain nampak arah hadapan yang sama.
func _rotasi_visual(pemain: Node2D) -> float:
	# Jangan bergantung pada `visible`: visual cut-out (mod lalai) menyorok
	# SpriteBase/SpriteAngkasa, tetapi rotation sprite masih menyimpan arah
	# hadap sebenar. Dalam state angkasa, SpriteBase ialah rotation basi dari
	# sebelum tukar state, jadi mesti guna SpriteAngkasa walaupun tersorok.
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
	if _state_pemain(pemain) == "angkasa" and angkasa != null:
		return angkasa.rotation
	var base := pemain.get_node_or_null("SpriteBase") as Node2D
	if base != null:
		return base.rotation
	if angkasa != null:
		return angkasa.rotation
	return pemain.rotation

func _state_pemain(pemain: Node2D) -> String:
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa != null and str(semasa.name).to_lower().contains("angkasa"):
			return "angkasa"
	return "base"

## Cermin pemain jauh: lapisan 1 bila di luar kapal (pejal terhadap pemain
## tempatan), lapisan 0 bila dalam kapal (badan kapal yang pejal). Topeng 0
## sentiasa supaya fizik cermin sendiri tidak bergerak.
func _kemas_kini_lapisan_pemain_jauh(nod, dalam_kapal: bool) -> void:
	if nod == null or not is_instance_valid(nod) or not (nod is CharacterBody2D):
		return
	var badan := nod as CharacterBody2D
	var lapisan := 0 if dalam_kapal else 1
	if badan.collision_layer != lapisan:
		badan.collision_layer = lapisan
	if badan.collision_mask != 0:
		badan.collision_mask = 0

func _lombong_sama(a, b) -> bool:
	if typeof(a) != TYPE_DICTIONARY or typeof(b) != TYPE_DICTIONARY:
		return false
	for k in ["hidup", "menyentuh", "warna", "warna_alur", "meteorit", "alat"]:
		if a.get(k, null) != b.get(k, null):
			return false
	return true

func _gerakkan_pemain_jauh(delta: float) -> void:
	for id in _pemain_jauh.keys():
		_metrik_frame += 1
		var nod = _pemain_jauh[id]
		if not is_instance_valid(nod):
			continue
		# Meta animasi harvest pemain jauh tamat ikut sela ketukan server.
		if bool(nod.get_meta("harvest_jauh_aktif", false)) \
				and Time.get_ticks_msec() / 1000.0 >= float(nod.get_meta("harvest_jauh_sampai", 0.0)):
			nod.set_meta("harvest_jauh_aktif", false)
		var sasaran: Vector2 = _posisi_sasaran.get(id, nod.global_position)
		if not _boleh_papar_jauh(_kunci_jauh(KUNCI_JAUH_PEMAIN, str(id)), sasaran):
			_metrik_frame_langkau += 1
			continue
		var pos_sebelum: Vector2 = nod.global_position
		var jarak: float = pos_sebelum.distance_to(sasaran)
		if _dalam_snap_entiti() or jarak > JARAK_SNAP_ENTITI:
			nod.global_position = sasaran
		elif jarak > 0.01:
			nod.global_position = nod.global_position.lerp(sasaran, minf(1.0, 15.0 * delta))
		# Simpan kadar gerak sebenar supaya api jetpack ikut gerakan yang
		# kelihatan (sasaran bergerak / pemain bergerak), bukan nilai lama.
		if delta > 0.0 and nod.global_position != pos_sebelum:
			var kadar: float = nod.global_position.distance_to(pos_sebelum) / delta
			var bergerak_baru := kadar > JARAK_BERGERAK_JAUH
			if bool(_bergerak_jauh.get(id, false)) != bergerak_baru:
				_bergerak_jauh[id] = bergerak_baru
		_pastikan_alpha_penuh_jauh(nod)
		if _kapal_server.is_empty() or bool((_lombong_jauh.get(id, {}) as Dictionary).get("hidup", false)) or _kapal_jauh.has(id):
			_kemas_kini_lombong_jauh(id, nod)
		_kemas_kini_jet_jauh(id, nod)

## Pakai ID lapisan kawasan pada pemain jauh. Visual pemain remote ikut ID
## lapisan dia: ID 0 (bumbung/luar) dilukis di atas bumbung, ID 1 di bawah.
func _pakai_lapisan_pemain_jauh(nod, id: String) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var lap: int = int(_lapisan_jauh.get(id, 0))
	if nod.has_method("tetapkan_id_lapisan_kawasan"):
		nod.call("tetapkan_id_lapisan_kawasan", lap)
	elif "id_lapisan_kawasan" in nod:
		nod.set("id_lapisan_kawasan", lap)
	else:
		nod.set_meta("id_lapisan_kawasan", lap)
	# Z ikut resolver berpusat: ID 0 dalam footprint bumbung -> z 51,
	# cut-out 53; ID 1 dalam -> z asal 10, cut-out 12.
	if nod is Node2D:
		LapisanRef.atur_z_pada_posisi(nod as Node2D)
	var cut := (nod as Node).get_node_or_null("AuroraVisual/CutoutVisual")
	if cut != null and cut.has_method("kemas_z_lapisan"):
		cut.call("kemas_z_lapisan")


## ID lapisan kawasan bagi pemain MP berdasarkan id pemilik dalam data server.
func _id_lapisan_pemain_mp(id_pemain: String) -> int:
	if id_pemain == "":
		return LapisanRef.ID_LUAR
	if id_pemain == str(NetworkManager.user_id):
		var pt := get_tree().get_first_node_in_group("Player") if is_inside_tree() else null
		return LapisanRef.id_dari_nod(pt) if pt != null else LapisanRef.ID_LUAR
	var pj = _pemain_jauh.get(id_pemain, null)
	if pj != null and is_instance_valid(pj) and pj is Node:
		return LapisanRef.id_dari_nod(pj as Node)
	return int(_lapisan_jauh.get(id_pemain, LapisanRef.ID_LUAR))


func _on_world_update(players: Dictionary) -> void:
	_catat_snapshot()
	var masih_ada := {}
	for kunci in players.keys():
		var id := str(kunci)
		if id == NetworkManager.user_id:
			continue
		masih_ada[id] = true
		var data = players[kunci]
		if typeof(data) != TYPE_DICTIONARY:
			continue
		_status_jauh[id] = {
			"hunger": float(data.get("hunger", 100.0)),
			"thirsty": float(data.get("thirsty", 100.0)),
			"oxygen": float(data.get("oxygen", 100.0)),
		}
		var mati_baru := bool(data.get("mati", false))
		var mati_berubah: bool = not _mati_jauh.has(id) or bool(_mati_jauh.get(id, false)) != mati_baru
		if mati_berubah:
			_mati_jauh[id] = mati_baru
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var paksa_snap := bool(data.get("snap", false))
		var state_baru := "angkasa" if str(data.get("state", "base")) == "angkasa" else "base"
		var state_berubah: bool = not _state_jauh.has(id) or str(_state_jauh.get(id, "")) != state_baru
		if state_berubah:
			_state_jauh[id] = state_baru
		var lapisan_baru := int(data.get("id_lapisan", 0))
		var lapisan_berubah: bool = not _lapisan_jauh.has(id) or int(_lapisan_jauh.get(id, 0)) != lapisan_baru
		if lapisan_berubah:
			_lapisan_jauh[id] = lapisan_baru
		var rot_baru := {
			"rot": float(data.get("rot", 0.0)),
			"rot_visual": float(data.get("rot_visual", float(data.get("rot", 0.0)))),
		}
		var rot_lama: Dictionary = _putaran_jauh.get(id, {})
		var rot_berubah: bool = rot_lama.is_empty() \
			or float(rot_lama.get("rot", 0.0)) != float(rot_baru["rot"]) \
			or float(rot_lama.get("rot_visual", 0.0)) != float(rot_baru["rot_visual"])
		if rot_berubah:
			_putaran_jauh[id] = rot_baru
		var l = data.get("lombong", {})
		var l_baru: Dictionary = l if typeof(l) == TYPE_DICTIONARY else {}
		var lombong_berubah: bool = not _lombong_jauh.has(id) or not _lombong_sama(_lombong_jauh.get(id, {}), l_baru)
		if lombong_berubah:
			_lombong_jauh[id] = l_baru
		# Animasi lombong pemain jauh (berjalan kaki) ikut keadaan server.
		var nod_lombong := _pemain_jauh.get(id) as Node
		if nod_lombong != null and is_instance_valid(nod_lombong):
			nod_lombong.set_meta("lombong_jauh_aktif", _lombong_berjalan_kaki(l_baru))
		var dalam_baru := bool(data.get("dalam_kapal", false))
		var dalam_berubah: bool = not _dalam_kapal_jauh.has(id) or bool(_dalam_kapal_jauh.get(id, false)) != dalam_baru
		if dalam_berubah:
			_dalam_kapal_jauh[id] = dalam_baru
		var perisai_baru := int(data.get("perisai", 0))
		var perisai_berubah: bool = not _perisai_jauh.has(id) or int(_perisai_jauh.get(id, 0)) != perisai_baru
		if perisai_berubah:
			_perisai_jauh[id] = perisai_baru
		var cas_baru := bool(data.get("cas", false))
		var cas_berubah: bool = not _cas_jauh.has(id) or bool(_cas_jauh.get(id, false)) != cas_baru
		if cas_berubah:
			_cas_jauh[id] = cas_baru
		var aurora_baru := int(data.get("aurora", 0))
		var aurora_berubah: bool = not _aurora_jauh.has(id) or int(_aurora_jauh.get(id, 0)) != aurora_baru
		if aurora_berubah:
			_aurora_jauh[id] = aurora_baru
		var peralatan_berubah: bool = false
		if data.has("peralatan") and typeof(data.get("peralatan")) == TYPE_DICTIONARY:
			var peralatan_baru: Dictionary = {}
			var mentah: Dictionary = data.get("peralatan", {})
			for slot in ["body", "head", "leg", "hand", "backpack"]:
				var id_eq: String = str(mentah.get(slot, ""))
				if id_eq != "":
					peralatan_baru[slot] = id_eq
			peralatan_berubah = not _peralatan_jauh.has(id) \
				or _peralatan_jauh.get(id, {}) != peralatan_baru
			if peralatan_berubah:
				_peralatan_jauh[id] = peralatan_baru.duplicate()
		var tool_weapon_berubah: bool = false
		if data.has("tool_weapon") and typeof(data.get("tool_weapon")) == TYPE_DICTIONARY:
			var tw_baru: Dictionary = {}
			var tw_mentah: Dictionary = data.get("tool_weapon", {})
			for slot in ["left_hand", "right_hand", "drone", "attachment"]:
				var id_tw: String = str(tw_mentah.get(slot, ""))
				if id_tw != "":
					tw_baru[slot] = id_tw
			# Migrasi data lama {tool, weapon} untuk klien lama.
			var lama_tool: String = str(tw_mentah.get("tool", ""))
			if lama_tool != "" and not tw_baru.has("right_hand"):
				tw_baru["right_hand"] = lama_tool
			var lama_weapon: String = str(tw_mentah.get("weapon", ""))
			if lama_weapon.begins_with("drone_") and not tw_baru.has("drone"):
				tw_baru["drone"] = lama_weapon
			elif lama_weapon != "" and not tw_baru.has("right_hand"):
				tw_baru["right_hand"] = lama_weapon
			tool_weapon_berubah = not _tool_weapon_jauh.has(id) \
				or _tool_weapon_jauh.get(id, {}) != tw_baru
			if tool_weapon_berubah:
				_tool_weapon_jauh[id] = tw_baru.duplicate()
				var nod_tw = _pemain_jauh.get(id)
				if nod_tw != null and is_instance_valid(nod_tw):
					EquipSenjataRef.set_slot_items(nod_tw, tw_baru.duplicate())
		var tool_upgrade_berubah: bool = false
		var upg_mentah = data.get("tool_weapon_upgrade", null)
		if typeof(upg_mentah) == TYPE_DICTIONARY:
			var upg_baru: Dictionary = {}
			var upg_src: Dictionary = upg_mentah
			for slot_u in ["left_hand", "right_hand", "drone"]:
				var u_slot = upg_src.get(slot_u, null)
				if typeof(u_slot) != TYPE_DICTIONARY:
					continue
				var u_bersih: Dictionary = {}
				if bool((u_slot as Dictionary).get("lamp", false)):
					u_bersih["lamp"] = true
				var lvl_u: int = clampi(int((u_slot as Dictionary).get("upgrade_dura", 0)), 0, GunUpgradeRef.MAX_LEVEL)
				if lvl_u > 0:
					u_bersih["upgrade_dura"] = lvl_u
				if not u_bersih.is_empty():
					upg_baru[str(slot_u)] = u_bersih
			tool_upgrade_berubah = not _tool_weapon_upgrade_jauh.has(id) \
				or _tool_weapon_upgrade_jauh.get(id, {}) != upg_baru
			if tool_upgrade_berubah:
				_tool_weapon_upgrade_jauh[id] = upg_baru
		var tool_dura_berubah: bool = false
		var ed_mentah = data.get("equip_dura", null)
		if typeof(ed_mentah) == TYPE_DICTIONARY:
			var tw_dura_mentah = (ed_mentah as Dictionary).get("tool_weapon", {})
			var tw_dura_baru: Dictionary = (tw_dura_mentah as Dictionary).duplicate(true) if typeof(tw_dura_mentah) == TYPE_DICTIONARY else {}
			tool_dura_berubah = not _tool_weapon_dura_jauh.has(id) \
				or _tool_weapon_dura_jauh.get(id, {}) != tw_dura_baru
			if tool_dura_berubah:
				_tool_weapon_dura_jauh[id] = tw_dura_baru
		var senjata_baru := str(data.get("senjata_aktif", ""))
		if senjata_baru != EquipSenjataRef.ID_PISTOL:
			senjata_baru = ""
		var senjata_berubah: bool = not _senjata_aktif_jauh.has(id) \
			or str(_senjata_aktif_jauh.get(id, "")) != senjata_baru
		if senjata_berubah:
			_senjata_aktif_jauh[id] = senjata_baru
		var nama_baru := str(data.get("nama", ""))
		var nama_berubah: bool = not _nama_pemain.has(id) or str(_nama_pemain.get(id, "")) != nama_baru
		if nama_berubah:
			_nama_pemain[id] = nama_baru
		if data.has("bergerak"):
			var bergerak_net := bool(data.get("bergerak", false))
			if bool(_bergerak_jauh.get(id, false)) != bergerak_net:
				_bergerak_jauh[id] = bergerak_net
		var pos_lama: Vector2 = _posisi_sasaran.get(id, pos)
		var pos_berubah: bool = not _posisi_sasaran.has(id) or pos_lama.distance_squared_to(pos) > 0.000001
		if paksa_snap:
			_posisi_sasaran[id] = pos
			_pos_terakhir_jauh[id] = pos
			var nod_snap = _pemain_jauh.get(id)
			if nod_snap != null and is_instance_valid(nod_snap):
				nod_snap.global_position = pos
			pos_berubah = true
		elif pos_berubah:
			_posisi_sasaran[id] = pos
		var met_baru = _meteorit_dari_lombong(l_baru)
		var met_lama := str(_sasaran_meteorit_jauh.get(id, ""))
		if met_baru != "":
			_sasaran_meteorit_jauh[id] = met_baru
			# Mesej pos dihantar setiap 0.05 s; jangan ulang kilat setiap kali.
			# Kesan dimulakan sekali dan dikekalkan oleh _kemas_kini_kesan_meteorit.
			var met_nod = _meteorit.get(met_baru)
			if met_nod == null or not is_instance_valid(met_nod):
				# Meteorit belum tiba (spawn dari server lewat): cuba lagi
				# pada bingkai seterusnya selagi pemain masih melombong.
				_sasaran_meteorit_jauh.erase(id)
			elif met_lama != met_baru or not _meteorit_aktif_kesan.has(met_baru):
				_mula_kesan_meteorit(met_baru, met_nod, id)
			else:
				_memas_kini_spark_meteorit(met_nod)
		else:
			if met_lama != "":
				_sasaran_meteorit_jauh.erase(id)
				if str(_meteorit_aktif_kesan.get(met_lama, "")) == id:
					_hentikan_kesan_meteorit(met_lama)
		# Jantina visual pemain jauh: ikut snapshot jika ada, fallback lelaki.
		var jantina_mentah := str(data.get("jantina", "lelaki")).to_lower()
		var jantina_baru: String = "perempuan" if jantina_mentah == "perempuan" else "lelaki"
		if not _jantina_jauh.has(id) or str(_jantina_jauh.get(id, "lelaki")) != jantina_baru:
			_jantina_jauh[id] = jantina_baru
		# Pilihan kepala variasi pemain jauh: snapshot jika ada; klien lama
		# atau nilai tidak sah guna lalai 87.
		var kepala_baru: int = EquipAuroraRef.kepala_sah(int(data.get("kepala", 0)))
		if kepala_baru == 0:
			kepala_baru = EquipAuroraRef.KEPALA_LALAI
		if not _kepala_jauh.has(id) or int(_kepala_jauh.get(id, EquipAuroraRef.KEPALA_LALAI)) != kepala_baru:
			_kepala_jauh[id] = kepala_baru
		# Profil kepala berlapis pemain jauh (jika dihantar snapshot).
		var gaya_baru: int = 0
		if data.has("gaya_rambut"):
			gaya_baru = ProfilPemainRef.gaya_lapisan(data.get("gaya_rambut", 0))
		var gaya_berubah: bool = int(_gaya_rambut_jauh.get(id, 0)) != gaya_baru
		if gaya_baru != 0:
			_gaya_rambut_jauh[id] = gaya_baru
		else:
			_gaya_rambut_jauh.erase(id)
		var kulit_baru: int = -1
		if data.has("warna_kulit"):
			kulit_baru = clampi(int(data.get("warna_kulit", 0)), 0, ProfilPemainRef.WARNA_KULIT.size() - 1)
		var kulit_berubah: bool = int(_warna_kulit_jauh.get(id, -1)) != kulit_baru
		if kulit_baru >= 0:
			_warna_kulit_jauh[id] = kulit_baru
		else:
			_warna_kulit_jauh.erase(id)
		var rambut_baru: int = -1
		if data.has("warna_rambut"):
			rambut_baru = clampi(int(data.get("warna_rambut", 0)), 0, ProfilPemainRef.WARNA_RAMBUT.size() - 1)
		var rambut_berubah: bool = int(_warna_rambut_jauh.get(id, -1)) != rambut_baru
		if rambut_baru >= 0:
			_warna_rambut_jauh[id] = rambut_baru
		else:
			_warna_rambut_jauh.erase(id)
		var profil_berubah: bool = gaya_berubah or kulit_berubah or rambut_berubah
		# Pemain yang baru masuk: terus letak di posisi server (tiada lerp dari bucu).
		var baru: bool = not _pemain_jauh.has(id) or not is_instance_valid(_pemain_jauh[id])
		if baru:
			_spawn_pemain_jauh(id, pos)
			_pakai_status_jauh(_pemain_jauh.get(id), id)
			_pakai_lapisan_pemain_jauh(_pemain_jauh.get(id), id)
			_catat_item(true, not _objek_dekat(pos))
			continue
		var nod_jauh = _pemain_jauh[id]
		if nod_jauh != null and is_instance_valid(nod_jauh):
			if lapisan_berubah:
				_pakai_lapisan_pemain_jauh(nod_jauh, id)
			var jantina_nod: String = str(_jantina_jauh.get(id, "lelaki"))
			if str(nod_jauh.get_meta("jantina", "")) != jantina_nod:
				nod_jauh.set_meta("jantina", jantina_nod)
			var kepala_nod: int = int(_kepala_jauh.get(id, EquipAuroraRef.KEPALA_LALAI))
			if int(nod_jauh.get_meta("kepala", 0)) != kepala_nod:
				nod_jauh.set_meta("kepala", kepala_nod)
			if _gaya_rambut_jauh.has(id):
				var gaya_nod: int = int(_gaya_rambut_jauh.get(id, 0))
				if int(nod_jauh.get_meta("gaya_rambut", 0)) != gaya_nod or typeof(nod_jauh.get_meta("gaya_rambut", null)) != TYPE_INT:
					nod_jauh.set_meta("gaya_rambut", gaya_nod)
			elif nod_jauh.has_meta("gaya_rambut"):
				nod_jauh.remove_meta("gaya_rambut")
			if _warna_kulit_jauh.has(id):
				var kulit_nod: int = int(_warna_kulit_jauh.get(id, 0))
				if int(nod_jauh.get_meta("warna_kulit", -1)) != kulit_nod:
					nod_jauh.set_meta("warna_kulit", kulit_nod)
			elif nod_jauh.has_meta("warna_kulit"):
				nod_jauh.remove_meta("warna_kulit")
			if _warna_rambut_jauh.has(id):
				var rambut_nod: int = int(_warna_rambut_jauh.get(id, 0))
				if int(nod_jauh.get_meta("warna_rambut", -1)) != rambut_nod:
					nod_jauh.set_meta("warna_rambut", rambut_nod)
			elif nod_jauh.has_meta("warna_rambut"):
				nod_jauh.remove_meta("warna_rambut")
		_pakai_status_jauh(nod_jauh, id)
		var dekat := _objek_dekat(pos)
		if mati_berubah and nod_jauh != null and is_instance_valid(nod_jauh):
			var hc_jauh = nod_jauh.get_node_or_null("HealthComponent")
			if hc_jauh != null and hc_jauh.has_method("set_ikon_mati_aktif"):
				hc_jauh.call("set_ikon_mati_aktif", mati_baru)
		var ada_perubahan_visual := state_berubah or rot_berubah or lombong_berubah or dalam_berubah or lapisan_berubah or nama_berubah or perisai_berubah or cas_berubah or aurora_berubah or peralatan_berubah or tool_weapon_berubah or tool_upgrade_berubah or tool_dura_berubah or senjata_berubah or mati_berubah or profil_berubah
		if not pos_berubah and not ada_perubahan_visual:
			_catat_item(false, not dekat, true)
			continue
		if not ada_perubahan_visual and not dekat:
			# Hanya posisi berubah dan pemain jauh: sasaran simpan, paparan dikemas
			# kini oleh _gerakkan_pemain_jauh pada jatah jarang / bila menghampiri.
			_catat_item(false, true, false)
			continue
		if state_berubah:
			_kemas_kini_state_jauh(id, nod_jauh)
		if rot_berubah or state_berubah:
			_putar_pemain_jauh(id, nod_jauh)
		if dalam_berubah:
			_kemas_kini_lapisan_pemain_jauh(nod_jauh, dalam_baru)
			if nod_jauh is CanvasItem:
				(nod_jauh as CanvasItem).visible = not dalam_baru
			if not dalam_baru:
				_pastikan_alpha_penuh_jauh(nod_jauh)
		if perisai_berubah or cas_berubah or aurora_berubah or peralatan_berubah or tool_weapon_berubah or tool_upgrade_berubah or tool_dura_berubah or senjata_berubah:
			_kemas_kini_kesan_pemain_jauh(id, nod_jauh)
		if nama_berubah:
			_kemas_kini_label_jauh(id)
		_catat_item(true, not dekat)
	for id in _pemain_jauh.keys():
		if not masih_ada.has(id):
			_buang_pemain_jauh(id)

func _spawn_pemain_jauh(id: String, pos: Vector2) -> void:
	var pemain := PLAYER_SCENE.instantiate() as Node2D
	pemain.name = "PemainJauh_%s" % id
	pemain.set_meta("local", false)
	pemain.set_meta("id_jauh", id)
	# Cut-out lalai; jantina snapshot atau fallback lelaki; kepala lalai 87.
	pemain.set_meta("jantina", str(_jantina_jauh.get(id, "lelaki")))
	pemain.set_meta("kepala", int(_kepala_jauh.get(id, EquipAuroraRef.KEPALA_LALAI)))
	if _gaya_rambut_jauh.has(id):
		pemain.set_meta("gaya_rambut", int(_gaya_rambut_jauh.get(id, 0)))
	if _warna_kulit_jauh.has(id):
		pemain.set_meta("warna_kulit", int(_warna_kulit_jauh.get(id, 0)))
	if _warna_rambut_jauh.has(id):
		pemain.set_meta("warna_rambut", int(_warna_rambut_jauh.get(id, 0)))
	var ysort := get_parent().get_node_or_null("Y_Sort_Container")
	if ysort == null:
		ysort = get_parent()
	# Tambah ke pokok dahulu, kemudian set posisi global supaya tiada
	# pergerakan palsu dari (0,0) (bucu kiri skrin) ke lokasi server.
	pemain.position = Vector2.ZERO
	ysort.add_child(pemain)
	EquipAuroraRef.pastikan_visual(pemain)
	pemain.global_position = pos
	_kemas_kini_lapisan_pemain_jauh(pemain, bool(_dalam_kapal_jauh.get(id, false)))
	# Pemain jauh bukan pemain tempatan: jangan kongsi kumpulan Player.
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	var kamera := pemain.get_node_or_null("Camera2D")
	if kamera != null:
		kamera.queue_free()
	_pemain_jauh[id] = pemain
	_pos_terakhir_jauh[id] = pos
	_kemas_kini_state_jauh(id, pemain)
	_putar_pemain_jauh(id, pemain)
	_kecualikan_mob_pemain(pemain)
	_kemas_kini_lombong_jauh(id, pemain)
	_kemas_kini_jet_jauh(id, pemain)
	_kemas_kini_kesan_pemain_jauh(id, pemain)
	pemain.modulate = Color.WHITE
	pemain.visible = not bool(_dalam_kapal_jauh.get(id, false))
	if _dron_pending.has(id):
		var idx := int(_dron_pending[id])
		_dron_pending.erase(id)
		_on_drone_state_update({"id": id, "index": idx})
	_kemas_kini_label_jauh(id)
	_papar_kesan_kerosakan_tertunda(id)

## Kesan perisai (glow) dan caj (ikon kilat) pemain jauh daripada snapshot
## server. Guna scene/komponen singleplayer yang sama seperti pemain tempatan.
## Sync hunger/thirsty pemain jauh daripada snapshot dunia server (semua klien).
func _pakai_status_jauh(nod: Node, id: String) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var sp: Node = nod.get_node_or_null("StatusPemain")
	if sp == null:
		return
	var data: Dictionary = _status_jauh.get(id, {})
	sp.set("rangkaian", true)
	sp.call("pakai_nilai_server", float(data.get("hunger", 100.0)),
		float(data.get("thirsty", 100.0)), -1.0, -1.0,
		float(data.get("oxygen", 100.0)))

func _kemas_kini_kesan_pemain_jauh(id: String, nod: Node2D) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	var hc = nod.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("set_perisai_mp"):
		hc.call("set_perisai_mp", int(_perisai_jauh.get(id, 0)))
	var cas := nod.get_node_or_null("KesanCas") as Node2D
	if cas == null:
		cas = SKRIP_KESAN_CAS.new() as Node2D
		if cas != null:
			cas.name = "KesanCas"
			nod.add_child(cas)
	if cas != null and "aktif" in cas:
		cas.set("aktif", bool(_cas_jauh.get(id, false)))
	if _peralatan_jauh.has(id):
		EquipAuroraRef.set_slot_items(nod, _peralatan_jauh.get(id, {}))
	else:
		EquipAuroraRef.set_mask(nod, int(_aurora_jauh.get(id, 0)))
	if _tool_weapon_jauh.has(id):
		EquipSenjataRef.set_slot_items(nod, _tool_weapon_jauh.get(id, {}))
	if _tool_weapon_upgrade_jauh.has(id):
		EquipSenjataRef.pakai_upgrade_map(nod, _tool_weapon_upgrade_jauh.get(id, {}))
	if _tool_weapon_dura_jauh.has(id):
		DurabilityRef.pakai_equip_dura(nod, {"tool_weapon": _tool_weapon_dura_jauh.get(id, {})})
	EquipSenjataRef.set_senjata_aktif(nod, str(_senjata_aktif_jauh.get(id, "")))

## Kecualikan badan pemain (tempatan atau jauh) daripada badan cermin musuh
## supaya pemain boleh menembusi mob. Kapal tidak dikecualikan. Dipasang dua
## hala, sekali sahaja bagi setiap pasangan nod.
func _kecualikan_mob_pemain(nod: Node2D) -> void:
	if not (nod is PhysicsBody2D):
		return
	for id in _musuh.keys():
		var m = _musuh.get(id)
		if m == null or not is_instance_valid(m) or not (m is PhysicsBody2D):
			continue
		var kunci := "kecuali_mob_%s" % str(id)
		if int(nod.get_meta(kunci, 0)) == m.get_instance_id():
			continue
		JenisMob.tambah_exception_dua_hala(nod as PhysicsBody2D, m as PhysicsBody2D)
		nod.set_meta(kunci, m.get_instance_id())

## Samakan state visual pemain jauh dengan state daripada server.
func _kemas_kini_state_jauh(id: String, nod: Node2D) -> void:
	var hc_ikon = nod.get_node_or_null("HealthComponent")
	if hc_ikon != null and hc_ikon.has_method("set_ikon_mati_aktif"):
		hc_ikon.call("set_ikon_mati_aktif", bool(_mati_jauh.get(id, false)))
	var sm = nod.get_node_or_null("StateMachine")
	if sm == null:
		return
	var nama_state := "angkasa" if str(_state_jauh.get(id, "base")) == "angkasa" else "base"
	var nama_nod := "AngkasaState" if nama_state == "angkasa" else "BaseState"
	var semasa = sm.get("state_sekarang")
	if semasa == null or str(semasa.name) != nama_nod:
		var state_baru = sm.get_node_or_null(nama_nod)
		if state_baru != null:
			sm.call("tukar_state", state_baru)
			# State berubah: jangan bawa alpha kilat/teleport lama ke state baru.
			_pulihkan_alpha_penuh_jauh(nod)
	# Posisi pemain jauh diurus MultiplayerWorld; jangan biar fizik state
	# (terutama AngkasaState) tarik dia balik ke posisi spawn.
	sm.set_physics_process(false)
	# Api jetpack dimatikan bila bertukar ke base; _kemas_kini_jet_jauh yang
	# menyalakannya semasa bergerak di angkasa.
	if nama_state != "angkasa":
		var jet := nod.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
		if jet != null and jet.emitting:
			jet.emitting = false
			jet.restart()
			jet.emitting = false
	# Pastikan sprite yang betul kelihatan mengikut state sebenar. State
	# masuk_state() menyembunyikan sprite lain, tetapi jangan bergantung
	# pada urutan isyarat; semak terus setiap bingkai.
	_samakan_sprite_state(nod, nama_state)

## Sprite angkasa untuk state angkasa, sprite base untuk state base.
func _samakan_sprite_state(nod: Node2D, nama_state: String) -> void:
	var angkasa := nod.get_node_or_null("SpriteAngkasa") as Node2D
	var base := nod.get_node_or_null("SpriteBase") as Node2D
	if nama_state == "angkasa":
		# Semasa animasi lombong aktif, sprite angkasa asal kekal tersorok.
		var sedang_lombong := bool(nod.get_meta("lombong_jauh_aktif", false))
		if angkasa != null and not angkasa.visible and not sedang_lombong:
			angkasa.visible = true
		if base != null and base.visible:
			base.visible = false
	else:
		if base != null and not base.visible:
			base.visible = true
		if angkasa != null and angkasa.visible:
			angkasa.visible = false

## Hidupkan/matikan api jetpack pemain jauh sama seperti single player:
## api hanya menyala dalam AngkasaState bila pemain itu bergerak, dan
## berhenti bila dia berhenti. Kesan single player (AstroAngkasaState.set_jet_aktif)
## tidak diubah; pemain jauh memakai node JetThruster yang sama.
func _kemas_kini_jet_jauh(id: String, nod: Node2D) -> void:
	var jet := nod.get_node_or_null("SpriteAngkasa/JetThruster") as CPUParticles2D
	if jet == null:
		return
	var di_angkasa: bool = str(_state_jauh.get(id, "base")) == "angkasa"
	var bergerak: bool = bool(_bergerak_jauh.get(id, false)) and di_angkasa
	if bergerak:
		if not jet.emitting:
			jet.emitting = true
	elif jet.emitting:
		jet.emitting = false
		jet.restart()
		jet.emitting = false

## Putar sprite pemain jauh ikut orientasi yang dihantar pemain asal.
func _putar_pemain_jauh(id: String, nod: Node2D) -> void:
	var r: Dictionary = _putaran_jauh.get(id, {})
	if r.is_empty():
		return
	var rot_visual: float = float(r.get("rot_visual", nod.rotation))
	nod.rotation = float(r.get("rot", nod.rotation))
	if _state_jauh.get(id, "base") == "angkasa":
		var angkasa := nod.get_node_or_null("SpriteAngkasa") as Node2D
		if angkasa != null:
			angkasa.rotation = rot_visual
	else:
		var base := nod.get_node_or_null("SpriteBase") as Node2D
		if base != null:
			base.rotation = rot_visual
		# BaseState memutar CollisionShape2D bersama sprite; samakan supaya
		# pemain jauh tidak nampak kaku pada satu arah.
		var kolider := nod.get_node_or_null("CollisionShape2D") as Node2D
		if kolider != null:
			kolider.rotation = rot_visual

# ==========================================================
# MUSUH (dimiliki server)
# ==========================================================
func _state_musuh_sama(a, b) -> bool:
	if typeof(a) != TYPE_DICTIONARY or typeof(b) != TYPE_DICTIONARY:
		return false
	for k in ["jenis_state", "keadaan", "marah", "fasa", "amaran"]:
		if a.get(k, null) != b.get(k, null):
			return false
	return true

func _on_musuh_update(data: Dictionary) -> void:
	_catat_snapshot()
	var separa := str(data.get("type", "")) == "musuh_laju"
	if not separa and data.has("serangan") and typeof(data["serangan"]) == TYPE_DICTIONARY:
		var ser: Dictionary = data["serangan"]
		StorThreat.pakai_server(int(ser.get("bunuh", 0)), float(ser.get("masa", -1.0)))
	if not separa and data.has("sarang") and typeof(data["sarang"]) == TYPE_ARRAY:
		var sar = data["sarang"]
		if _sarang_terakhir == null or sar != _sarang_terakhir:
			_sarang_terakhir = sar
			_kemas_kini_sarang_server(sar)
	var senarai = data.get("musuh", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0" or wujud.has(id):
			continue
		wujud[id] = true
		# Ikan yang sedang main animasi mati: jangan tulis semula posisi/HP
		# daripada snapshot; animasi tempatan yang dikawal peristiwa server.
		if _musuh_mati.has(id):
			continue
		var lama: Dictionary = _musuh_sasaran.get(id, {})
		var pos_lama: Vector2 = lama.get("pos", Vector2.INF)
		var rot_lama := float(lama.get("rot", 999999.0))
		var hp_lama := int(lama.get("hp", -999999))
		var state_lama = lama.get("state", {})
		var jenis_lama := str(lama.get("jenis", ""))
		var lari_lama := bool(lama.get("lari", false))
		var lapisan_lama := int(lama.get("lapisan", 0))
		var lapisan := int(item.get("lapisan", lapisan_lama))
		var lapisan_berubah: bool = lapisan != lapisan_lama
		var jenis_item := str(item.get("jenis", jenis_lama))
		if jenis_item == "":
			jenis_item = "husk"
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var hp := int(item.get("hp", hp_lama if hp_lama != -999999 else 1))
		# Guna semula dict state lama bila nilai sama; salin cetek hanya bila
		# ada perubahan (nilai state semuanya skalar, duplicate(true) tak perlu).
		var state: Dictionary = state_lama if typeof(state_lama) == TYPE_DICTIONARY else {}
		var salin_state: bool = typeof(state_lama) != TYPE_DICTIONARY
		for k in ["jenis_state", "keadaan", "marah", "fasa", "amaran"]:
			if item.has(k) and state.get(k) != item[k]:
				if not salin_state:
					state = state.duplicate()
					salin_state = true
				state[k] = item[k]
		for k in ["jenis_state", "keadaan", "marah", "fasa", "amaran"]:
			if not state.has(k):
				if not salin_state:
					state = state.duplicate()
					salin_state = true
				if k == "jenis_state":
					state[k] = 2
				elif k == "keadaan":
					state[k] = 0
				elif k == "marah":
					state[k] = 0.0
				elif k == "fasa":
					state[k] = ""
				else:
					state[k] = 0.0
		var seq_snap := int(data.get("seq", -1))
		var seq_lama := int(lama.get("seq", -1))
		# Snapshot penuh boleh tiba selepas snapshot laju dengan masa sampel
		# lebih lama. Jangan biar kinematik lama menulis semula posisi laju;
		# state/HP tetap dikemas kini.
		var gerak_basi: bool = seq_snap >= 0 and seq_lama >= 0 and seq_snap < seq_lama
		var pos_lama_sah: bool = pos_lama != Vector2.INF
		if gerak_basi and separa:
			continue
		if gerak_basi and pos_lama_sah:
			pos = pos_lama
			rot = rot_lama
		var masa_kini := Time.get_ticks_msec() / 1000.0
		var halaju_lama: Vector2 = lama.get("halaju", Vector2.ZERO)
		var halaju := halaju_lama
		var masa_snap := masa_kini
		if gerak_basi and pos_lama_sah:
			masa_snap = float(lama.get("masa", masa_kini))
		else:
			var ada_vel_server: bool = item.has("vx") or item.has("vy")
			if ada_vel_server:
				halaju = Vector2(float(item.get("vx", 0.0)), float(item.get("vy", 0.0)))
			elif pos_lama_sah:
				var dt := masa_kini - float(lama.get("masa", masa_kini))
				if dt > 0.001 and dt < 1.0:
					halaju = (pos - pos_lama) / dt
		var pos_berubah: bool = pos_lama.distance_squared_to(pos) > 0.000001
		var rot_berubah: bool = absf(rot_lama - rot) > 0.0001
		var hp_berubah: bool = hp_lama != hp
		var state_berubah: bool = not _state_musuh_sama(state_lama, state)
		var baru: bool = not _musuh.has(id) or not is_instance_valid(_musuh[id])
		var seq_simpan := seq_lama if gerak_basi and pos_lama_sah else (seq_snap if seq_snap >= 0 else seq_lama)
		_musuh_sasaran[id] = {
			"pos": pos, "rot": rot, "hp": hp, "state": state,
			"lapisan": lapisan,
			"masa": masa_snap, "halaju": halaju,
			"seq": seq_simpan,
			"lari": bool(item.get("lari", lari_lama)),
			"jenis": jenis_item,
		}
		var dekat := _objek_dekat(pos)
		if baru:
			# Semua musuh baharu masuk giliran; _physics_process mencipta
			# sebilangan kecil setiap bingkai supaya tiada freeze beramai-ramai.
			if _spawn_musuh_dalam_baris.has(id):
				_catat_item(false, not dekat, true)
			else:
				_tambah_spawn_musuh_tertunda(id)
				_catat_item(true, not dekat)
		else:
			if not pos_berubah and not rot_berubah and not hp_berubah and not state_berubah \
					and not lapisan_berubah:
				_catat_item(false, not dekat, true)
			else:
				if hp_berubah:
					_kemas_kini_musuh(_musuh[id], hp)
				if state_berubah:
					_kemas_kini_state_musuh(_musuh[id], state)
				if lapisan_berubah:
					_pakai_lapisan_musuh(_musuh[id], lapisan)
				# Perubahan posisi/rotasi saja untuk musuh jauh ditangguh ke
				# _gerakkan_musuh (jatah jarang / bila dekat).
				if not hp_berubah and not state_berubah and not dekat:
					_catat_item(false, true, false)
				else:
					_catat_item(true, not dekat)
			# Peristiwa mula mati yang tiba sebelum cermin mob wujud: main sekarang.
			if _musuh.has(id) and _ikan_mati_tertunda.has(id):
				var data_tertunda: Dictionary = _ikan_mati_tertunda[id]
				_ikan_mati_tertunda.erase(id)
				if str(data_tertunda.get("kesan", "")) == "musuh_mati":
					_main_kesan_musuh_mati(data_tertunda)
				else:
					_main_kesan_ikan_mati_mula(data_tertunda)
	if not separa:
		_musuh_aktif = wujud
		# Buang giliran spawn yang tidak lagi wujud dalam snapshot penuh (kecuali
		# lebah yang statusnya dikawal snapshot laju musuh_laju).
		for id_q in _spawn_musuh_tertunda.duplicate():
			var id_qs := str(id_q)
			if wujud.has(id_qs):
				continue
			var sq: Dictionary = _musuh_sasaran.get(id_qs, {})
			if not str(sq.get("jenis", "")).begins_with("lebah"):
				_batal_spawn_musuh_tertunda(id_qs)
		# Musuh yang tiada dalam senarai server sudah mati: buang dari klien.
		# Ikan yang sedang beranimasi dibuang selepas animasinya selesai.
		# Tahan 3 snapshot untuk elak pop bila culling/paket hilang.
		# Lebah tidak ada dalam snapshot penuh; ia dikawal musuh_laju di bawah.
		for id in _musuh.keys():
			if wujud.has(id):
				_musuh_hilang_frame.erase(id)
				continue
			if _musuh_mati.has(id) and not bool(_musuh_mati[id].get("selesai", false)):
				continue
			var sm: Dictionary = _musuh_sasaran.get(str(id), {})
			if str(sm.get("jenis", "")).begins_with("lebah"):
				continue
			if not _musuh_hilang_frame.has(id):
				_musuh_hilang_frame[id] = 0
			_musuh_hilang_frame[id] = int(_musuh_hilang_frame[id]) + 1
			if int(_musuh_hilang_frame[id]) >= 3 and _musuh.has(id):
				_musuh_hilang_frame.erase(id)
				_buang_musuh(id)
	else:
		# Snapshot laju (lebah/ikan lari): lebah hanya muncul di sini, jadi
		# buang lebah yang hilang dari musuh_laju (cth keluar radius culling).
		for id_q in _spawn_musuh_tertunda.duplicate():
			var id_qs := str(id_q)
			if wujud.has(id_qs):
				continue
			var sq: Dictionary = _musuh_sasaran.get(id_qs, {})
			if str(sq.get("jenis", "")).begins_with("lebah"):
				_batal_spawn_musuh_tertunda(id_qs)
		for id in _musuh.keys():
			if wujud.has(id):
				_musuh_hilang_frame.erase(id)
				continue
			if _musuh_mati.has(id) and not bool(_musuh_mati[id].get("selesai", false)):
				continue
			var sm: Dictionary = _musuh_sasaran.get(str(id), {})
			if not str(sm.get("jenis", "")).begins_with("lebah"):
				continue
			if not _musuh_hilang_frame.has(id):
				_musuh_hilang_frame[id] = 0
			_musuh_hilang_frame[id] = int(_musuh_hilang_frame[id]) + 1
			if int(_musuh_hilang_frame[id]) >= 3 and _musuh.has(id):
				_musuh_hilang_frame.erase(id)
				_buang_musuh(id)


func _scene_drone(index: int) -> PackedScene:
	if index < 0:
		return null
	var deployer = get_tree().get_first_node_in_group("DroneDeployer")
	if deployer != null and index < deployer.drone_scenes.size():
		return deployer.drone_scenes[index] as PackedScene
	if index < DRONE_SCENES.size():
		return DRONE_SCENES[index] as PackedScene
	return null

func _on_drone_state_update(data: Dictionary) -> void:
	var id_pemain := str(data.get("id", data.get("player", "")))
	if id_pemain == "":
		return
	var index := int(data.get("index", -1))
	# Kemas kini DroneDeployer tempatan bila state pemain ini.
	if id_pemain == NetworkManager.user_id:
		var deployer = get_tree().get_first_node_in_group("DroneDeployer")
		if deployer != null:
			# Keselamatan klien: dron tidak boleh ON semasa dalam kapal.
			if index >= 0 and deployer.has_method("sedang_dalam_kapal") \
					and bool(deployer.call("sedang_dalam_kapal")):
				index = -1
				NetworkManager.send({"type": "drone_toggle", "index": -1})
			deployer.active_index = index
			if deployer.has_method("_susun_tanda_aktif"):
				deployer.call("_susun_tanda_aktif")
	# Buang dron lama pemain ini.
	var lama = _dron_pemain.get(id_pemain, null)
	if lama != null and is_instance_valid(lama):
		lama.queue_free()
	_dron_pemain.erase(id_pemain)
	if index < 0:
		return
	var scene := _scene_drone(index)
	if scene == null:
		return
	var pemain: Node2D = null
	if id_pemain == NetworkManager.user_id:
		pemain = _pemain_tempatan()
	else:
		pemain = _pemain_jauh.get(id_pemain, null)
	if pemain == null or not is_instance_valid(pemain):
		if index >= 0:
			_dron_pending[id_pemain] = index
		else:
			_dron_pending.erase(id_pemain)
		return
	var dron := scene.instantiate() as Node2D
	if dron == null:
		return
	# Set target_player sebelum masuk pokok supaya _ready tidak ganti.
	dron.target_player = pemain
	if id_pemain != NetworkManager.user_id:
		dron.set_meta("mp_remote", true)
	dron.global_position = pemain.global_position
	get_tree().current_scene.add_child(dron)
	_dron_pemain[id_pemain] = dron


func _dapat_bekas_musuh() -> Node2D:
	if _bekas_musuh != null and is_instance_valid(_bekas_musuh):
		return _bekas_musuh
	var nod := Node2D.new()
	nod.name = "MusuhServer"
	get_parent().add_child(nod)
	_bekas_musuh = nod
	return nod

func _scene_musuh(jenis: String) -> PackedScene:
	if jenis.begins_with("semut:"):
		var laluan_semut := jenis.trim_prefix("semut:")
		if laluan_semut.contains("soldier"):
			return SEMUT_SOLDIER_SCENE
		if ResourceLoader.exists(laluan_semut):
			return load(laluan_semut) as PackedScene
		return SEMUT_WORKER_SCENE
	if jenis == "semut":
		return SEMUT_WORKER_SCENE
	if jenis.begins_with("lebah:"):
		var laluan := jenis.trim_prefix("lebah:")
		if ResourceLoader.exists(laluan):
			return load(laluan) as PackedScene
		return LEBAH_SCENE
	match jenis:
		"raider":
			return RAIDER_SCENE
		"boss":
			return BOSS_SCENE
		"lebah":
			return LEBAH_SCENE
		"fish":
			return FISH_SCENE
		"piranha":
			return PIRANHA_SCENE
		"putter":
			return PUTTER_SCENE
		_:
			return HUSK_SCENE

func _tambah_spawn_musuh_tertunda(id: String) -> void:
	if _spawn_musuh_dalam_baris.has(id):
		return
	_spawn_musuh_dalam_baris[id] = true
	_spawn_musuh_tertunda.append(id)

func _batal_spawn_musuh_tertunda(id: String) -> void:
	if not _spawn_musuh_dalam_baris.has(id):
		return
	_spawn_musuh_dalam_baris.erase(id)
	_spawn_musuh_tertunda.erase(id)
	_musuh_sasaran.erase(id)

func _kosongkan_spawn_musuh_tertunda() -> void:
	_spawn_musuh_tertunda.clear()
	_spawn_musuh_dalam_baris.clear()

## Cipta musuh baharu secara beransur (kuota + bajet masa) supaya kemasukan ke
## kawasan ramai musuh tidak membekukan main thread.
func _proses_spawn_musuh_tertunda() -> void:
	if _spawn_musuh_tertunda.is_empty():
		return
	var mula := Time.get_ticks_usec()
	var dikerjakan := 0
	while not _spawn_musuh_tertunda.is_empty() and dikerjakan < SPAWN_MUSUH_MAKS_BINGKAI:
		var id := str(_spawn_musuh_tertunda.pop_front())
		_spawn_musuh_dalam_baris.erase(id)
		if _musuh.has(id) and is_instance_valid(_musuh[id]):
			continue
		var s: Dictionary = _musuh_sasaran.get(id, {})
		if s.is_empty():
			continue
		var jenis := str(s.get("jenis", ""))
		if jenis == "":
			continue
		var st = s.get("state", {})
		_spawn_musuh(id, jenis, s.get("pos", Vector2.ZERO), float(s.get("rot", 0.0)),
			int(s.get("hp", 1)), st if typeof(st) == TYPE_DICTIONARY else {},
			int(s.get("lapisan", 0)))
		dikerjakan += 1
		if Time.get_ticks_usec() - mula >= SPAWN_MUSUH_BAJET_USEC:
			break

func _spawn_musuh(id: String, jenis: String, pos: Vector2, rot: float, hp: int, state: Dictionary = {},
		lapisan: int = 0) -> void:
	var scene := _scene_musuh(jenis)
	if scene == null:
		return
	var musuh := scene.instantiate() as Node2D
	if musuh == null:
		return
	musuh.name = "MusuhServer_%s" % id
	musuh.set_meta("dari_server", true)
	musuh.set_meta("id_server", id)
	_pakai_lapisan_musuh(musuh, lapisan)
	# Cermin visual sahaja: jangan biar AI, spawner atau serangan balas
	# tempatan menggerakkan musuh ini.
	_dapat_bekas_musuh().add_child(musuh)
	# Keluarkan dari kumpulan AI SELEPAS masuk pokok: skrip mob menambah
	# kumpulan itu dalam _ready().
	for kumpulan in ["enemy", "enemies", "Raider", "Lebah", "PengawalLebah", "Mayat",
			JenisMob.KUMPULAN_MENGEJAR]:
		if musuh.is_in_group(kumpulan):
			musuh.remove_from_group(kumpulan)
	# Kumpulan sasaran dron (tidak kacau AI).
	musuh.add_to_group("enemy_mp")
	musuh.set_physics_process(false)
	musuh.set_process(false)
	# Mob cermin: semua jenis berada di lapisan 128 untuk sasaran peluru/dron
	# dan kapal kekal pejal terhadapnya. Pemain dikecualikan melalui exception
	# dalam _kecualikan_mob_pemain; topeng 0 supaya badan cermin tidak menolak
	# atau menarik badan lain.
	musuh.collision_layer = 128
	musuh.collision_mask = 0
	# Sesetengah mob (cth. boss) menetapkan semula lapisan/topeng secara deferred
	# dalam _ready; tetapkan semula selepas deferred supaya cermin kekal pasif.
	musuh.set_deferred("collision_layer", 128)
	musuh.set_deferred("collision_mask", 0)
	var penghalang := musuh.get_node_or_null("Penghalang") as StaticBody2D
	if penghalang != null:
		penghalang.collision_layer = 0
		penghalang.collision_mask = 0
		penghalang.set_deferred("collision_layer", 0)
		penghalang.set_deferred("collision_mask", 0)
	musuh.global_position = pos
	musuh.global_rotation = rot
	_kemas_kini_musuh(musuh, hp)
	_kemas_kini_state_musuh(musuh, state)
	_musuh[id] = musuh
	# Pemain sedia ada (tempatan dan jauh) perlu pengecualian dengan mob baharu.
	for pid in _pemain_jauh.keys():
		var pj = _pemain_jauh[pid]
		if pj != null and is_instance_valid(pj):
			_kecualikan_mob_pemain(pj)
	var pemain_tempatan := _pemain_tempatan()
	if pemain_tempatan != null and is_instance_valid(pemain_tempatan):
		_kecualikan_mob_pemain(pemain_tempatan)
	var jenis_masuk: String = AnimasiMasukRef.JENIS_MOB_TANAH
	if jenis.begins_with("lebah"):
		jenis_masuk = AnimasiMasukRef.JENIS_MOB_TERBANG
	elif jenis == "fish" or jenis == "piranha" or jenis == "putter":
		jenis_masuk = AnimasiMasukRef.JENIS_IKAN
	elif jenis.begins_with("semut"):
		jenis_masuk = AnimasiMasukRef.JENIS_SEMUT
	AnimasiMasukRef.mainkan(musuh, jenis_masuk)
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_MUSUH, id))

## Mob cermin klien ikut ID lapisan kawasan server (0 luar, 1 dalam
## TheAquaHusk). Tanpa ini husk dalam TheAquaHusk dianggap ID 0 di klien dan
## auto-aim/tembakan pemain ID 1 menolaknya (lapisan tidak sama).
func _pakai_lapisan_musuh(nod, lapisan: int) -> void:
	if nod == null or not is_instance_valid(nod) or not (nod is Node):
		return
	var n := nod as Node
	if lapisan > 0:
		n.set_meta(LapisanRef.META_ID_LAPISAN, lapisan)
	elif n.has_meta(LapisanRef.META_ID_LAPISAN):
		n.remove_meta(LapisanRef.META_ID_LAPISAN)


func _kemas_kini_musuh(nod, hp: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.get("hp") != null:
		nod.set("hp", hp)
	var hc: Node = nod.get_node_or_null("HealthComponent")
	if hc != null and hc.get("hp") != null:
		hc.set("hp", hp)

## Keadaan tempur cermin mob: jenis (neutral/aggressive/passive), keadaan dan
## fasa serangan datang daripada server. Ikon tembak dan senjata klien membaca
## nilai ini; AI cermin sendiri tidak berjalan.
func _kemas_kini_state_musuh(nod, state: Dictionary) -> void:
	if nod == null or not is_instance_valid(nod) or state.is_empty():
		return
	if "jenis" in nod:
		nod.set("jenis", int(state.get("jenis_state", 2)))
	if "keadaan" in nod:
		nod.set("keadaan", int(state.get("keadaan", 0)))
	if nod.has_method("pakai_state_server"):
		nod.call("pakai_state_server", state)
	# Segerakkan kumpulan muzik lawan dengan keadaan server (sama seperti SP).
	var mengejar: bool = JenisMob.mengejar_dari_state_server(
		nod, int(state.get("keadaan", 0)), float(state.get("marah", 0.0)))
	JenisMob.set_mengejar(nod, mengejar)

## Semak semula keahlian MobMengejar untuk semua mob cermin secara berkala:
## pemain atau mob boleh bergerak tanpa keadaan server berubah.
func _kemas_kini_muzik_musuh(delta: float) -> void:
	_masa_semak_musik_musuh += delta
	if _masa_semak_musik_musuh < SELA_SEMAK_MUSIK_MUSUH:
		return
	_masa_semak_musik_musuh = 0.0
	_segarkan_musik_musuh()

func _segarkan_musik_musuh() -> void:
	if _musuh.is_empty():
		return
	for id in _musuh.keys():
		var nod = _musuh[id]
		if nod == null or not is_instance_valid(nod):
			continue
		if _musuh_mati.has(id) or (nod is Node and (nod as Node).is_queued_for_deletion()):
			JenisMob.set_mengejar(nod, false)
			continue
		var s: Dictionary = _musuh_sasaran.get(str(id), {})
		var state = s.get("state", {})
		var st: Dictionary = state if typeof(state) == TYPE_DICTIONARY else {}
		var keadaan := int(st.get("keadaan", JenisMob.keadaan_nod(nod)))
		var marah := float(st.get("marah", 0.0))
		if st.is_empty() and "_marah" in nod:
			var m = nod.get("_marah")
			if typeof(m) == TYPE_FLOAT or typeof(m) == TYPE_INT:
				marah = float(m)
		JenisMob.set_mengejar(nod, JenisMob.mengejar_dari_state_server(nod, keadaan, marah))

## Keluarkan semua nod daripada kumpulan muzik lawan (logout/putus/sesi baharu).
func _bersihkan_kumpulan_muzik_musuh() -> void:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null:
		return
	for nod in pokok.get_nodes_in_group(JenisMob.KUMPULAN_MENGEJAR):
		if nod != null and is_instance_valid(nod) and nod is Node:
			(nod as Node).remove_from_group(JenisMob.KUMPULAN_MENGEJAR)

## Hentikan muzik lawan serta-merta dan reset pemasa TEMPOH_LAWAN Sfx.
func _hentikan_muzik_lawan_mp() -> void:
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null:
		return
	var sfx := pokok.root.get_node_or_null("Sfx")
	if sfx != null and sfx.has_method("hentikan_muzik_lawan"):
		sfx.call("hentikan_muzik_lawan")

func _gerakkan_musuh(delta: float) -> void:
	for id in _musuh.keys():
		_metrik_frame += 1
		var nod = _musuh.get(id)
		if nod == null or not is_instance_valid(nod):
			continue
		# Animasi mati ikan mengurus posisinya sendiri.
		if _musuh_mati.has(id):
			continue
		var sasaran: Dictionary = _musuh_sasaran.get(id, {})
		if sasaran.is_empty():
			continue
		var pos_asal: Vector2 = sasaran["pos"]
		var rot_sasaran := float(sasaran["rot"])
		var masa_snap := float(sasaran.get("masa", 0.0))
		var halaju: Vector2 = sasaran.get("halaju", Vector2.ZERO)
		var jenis_mob := str(sasaran.get("jenis", ""))
		var lari := bool(sasaran.get("lari", false))
		# Ikan, ikan lari dan lebah guna velocity server untuk gerak licin
		# setiap bingkai, bukan lerped ke posisi snapshot. Posisi snapshot
		# hanya betulkan drift (snap jika beza > 64 px).
		var lebah: bool = jenis_mob.begins_with("lebah")
		if jenis_mob == "fish" or lari or lebah:
			# Integrasi velocity setiap bingkai (macam single player).
			nod.global_position += halaju * delta
			# Sasaran drift: posisi server + velocity * umur (clamp 0.15 s).
			var umur := 0.0
			if masa_snap > 0.0:
				umur = clampf(Time.get_ticks_msec() / 1000.0 - masa_snap, 0.0, 0.15)
			var sasaran_drift := pos_asal + halaju * umur
			var jarak_drift: float = nod.global_position.distance_to(sasaran_drift)
			if jarak_drift > 64.0:
				nod.global_position = sasaran_drift
			elif jarak_drift > 0.5:
				nod.global_position = nod.global_position.lerp(sasaran_drift, minf(1.0, 5.0 * delta))
			# Putaran ikut arah gerakan (sama macam single player: ikan 8,
			# lebah 7 dalam _gerak).
			var kadar_putar := 7.0 if lebah else 8.0
			if halaju.length() > 0.01:
				var arah_sasaran := halaju.angle()
				nod.global_rotation = lerp_angle(nod.global_rotation, arah_sasaran, minf(1.0, kadar_putar * delta))
			else:
				nod.global_rotation = lerp_angle(nod.global_rotation, rot_sasaran, minf(1.0, kadar_putar * delta))
			if lebah and nod.has_method("animasi_cermin"):
				nod.call("animasi_cermin", delta)
			continue
		# Mob lain: logik sedia ada (ekstrapolasi + lerp/snap).
		var pos_sasaran := pos_asal
		if masa_snap > 0.0:
			var umur2 := Time.get_ticks_msec() / 1000.0 - masa_snap
			umur2 = clampf(umur2, 0.0, 0.15)
			pos_sasaran = pos_asal + halaju * umur2
		var jarak: float = nod.global_position.distance_to(pos_sasaran)
		var beza_rot: float = absf(angle_difference(nod.global_rotation, rot_sasaran))
		# Sudah tiba di sasaran dan tiada perubahan: jangan tulis semula nod.
		if jarak < 0.01 and beza_rot < 0.001:
			_metrik_frame_langkau += 1
			continue
		if not _boleh_papar_jauh(_kunci_jauh(KUNCI_JAUH_MUSUH, str(id)), pos_sasaran):
			_metrik_frame_langkau += 1
			continue
		if _dalam_snap_entiti() or jarak > JARAK_SNAP_ENTITI or not _objek_dekat(pos_sasaran):
			nod.global_position = pos_sasaran
			nod.global_rotation = rot_sasaran
		else:
			var laju := minf(1.0, 25.0 * delta)
			nod.global_position = nod.global_position.lerp(pos_sasaran, laju)
			nod.global_rotation = lerp_angle(nod.global_rotation, rot_sasaran, laju)

## Buang exception pemain-cermin mob sebelum cermin dimusnahkan supaya senarai
## exception pemain tidak menyimpan RID mob yang sudah bebas.
func _lepas_kecuali_mob_pemain(nod: Node) -> void:
	if nod == null or not is_instance_valid(nod) or not (nod is PhysicsBody2D):
		return
	var badan := nod as PhysicsBody2D
	for p in get_tree().get_nodes_in_group("Player"):
		if p == null or not is_instance_valid(p) or not (p is PhysicsBody2D):
			continue
		var pb := p as PhysicsBody2D
		pb.remove_collision_exception_with(badan)
		badan.remove_collision_exception_with(pb)
		for k in pb.get_meta_list():
			if str(k).begins_with("kecuali_mob_") and int(pb.get_meta(k, 0)) == badan.get_instance_id():
				pb.remove_meta(k)

func _buang_musuh(id: String) -> void:
	if _spawn_musuh_dalam_baris.has(id):
		_spawn_musuh_dalam_baris.erase(id)
		_spawn_musuh_tertunda.erase(id)
	var nod = _musuh.get(id)
	if nod != null and is_instance_valid(nod):
		JenisMob.set_mengejar(nod, false)
		_lepas_kecuali_mob_pemain(nod)
		nod.queue_free()
	_musuh.erase(id)
	_musuh_sasaran.erase(id)
	_musuh_mati.erase(id)
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_MUSUH, id))

## Peristiwa mula mati ikan daripada server: main animasi mati tempatan yang
## sama seperti singleplayer, tanpa spawn mayat dan tanpa ubah HP.
func _main_kesan_ikan_mati_mula(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0" or _musuh_mati.has(id):
		return
	var nod = _musuh.get(id)
	if nod == null or not is_instance_valid(nod):
		_ikan_mati_tertunda[id] = data
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rot := float(data.get("rot", 0.0))
	var arah := Vector2(float(data.get("arah_x", 1.0)), float(data.get("arah_y", 0.0)))
	_musuh_mati[id] = {"selesai": false}
	JenisMob.set_mengejar(nod, false)
	var hc = nod.get_node_or_null("HealthComponent")
	if hc != null and hc.has_method("mainkan_animasi_mati_klien"):
		hc.call("mainkan_animasi_mati_klien", pos, rot, arah)
	else:
		nod.set_meta("mati_klien_selesai", true)

## Semak ikan yang sedang beranimasi mati: tandakan selesai dan buang cermin
## selepas server mengecualikannya daripada snapshot.
func _kemas_kini_musuh_mati() -> void:
	for id in _musuh_mati.keys():
		var id_s := str(id)
		var nod = _musuh.get(id_s)
		if nod == null or not is_instance_valid(nod):
			_buang_musuh(id_s)
			continue
		if not bool(_musuh_mati[id_s].get("selesai", false)) and bool(nod.get_meta("mati_klien_selesai", false)):
			_musuh_mati[id_s]["selesai"] = true
		if bool(_musuh_mati[id_s].get("selesai", false)) and not _musuh_aktif.has(id_s):
			_buang_musuh(id_s)

## Peristiwa mula mati mob bukan ikan (Husk/Raider/Boss/Lebah/Piranha/
## PutterFish) daripada server: main animasi dan bunyi tempatan yang sama,
## tanpa spawn mayat atau drop tempatan.
func _main_kesan_musuh_mati(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0" or _musuh_mati.has(id):
		return
	var nod = _musuh.get(id)
	if nod == null or not is_instance_valid(nod):
		_ikan_mati_tertunda[id] = data
		return
	_musuh_mati[id] = {"selesai": false}
	JenisMob.set_mengejar(nod, false)
	if nod.has_method("mainkan_mati_klien"):
		nod.call("mainkan_mati_klien")
	else:
		var hc = nod.get_node_or_null("HealthComponent")
		if hc != null and hc.has_method("mainkan_mati_klien"):
			hc.call("mainkan_mati_klien")
		else:
			(nod as Node).set_meta("mati_klien_selesai", true)

## Peristiwa mayat baharu daripada server.
func _main_kesan_mayat_muncul(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0" or (_mayat_server.has(id) and is_instance_valid(_mayat_server[id])):
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rot := float(data.get("rot", 0.0))
	var rupa = data.get("rupa", {})
	_spawn_mayat_server(id, pos, rot, int(data.get("jumlah_harvest", 0)), int(data.get("baki", -1)), float(data.get("sela_harvest", 1.0)), str(data.get("scene_path", "")), rupa if typeof(rupa) == TYPE_DICTIONARY else {})

## Peristiwa ketukan harvest mayat daripada server: segerakkan baki dan main
## kesan ketuk; bila baki 0, main kesan hancur dan buang cermin untuk semua.
func _main_kesan_mayat_harvest(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0":
		return
	var baki := int(data.get("baki", 0))
	var sela := maxf(float(data.get("sela_harvest", 1.0)), 0.1)
	var oleh := str(int(data.get("oleh", 0)))
	# Kapal lombong menuai mayat: tiada animasi atau bunyi kapak pemain.
	var oleh_kapal: bool = int(data.get("kapal", 0)) > 0
	var guna_alat: bool = bool(data.get("alat", true))
	if not oleh_kapal and guna_alat:
		# Pemain jauh MP: papar animasi pickaxe yang sama untuk tempoh ketukan.
		if oleh != "" and oleh != "0" and oleh != str(NetworkManager.user_id):
			var jauh = _pemain_jauh.get(oleh)
			if jauh != null and is_instance_valid(jauh):
				jauh.set_meta("harvest_jauh_aktif", true)
				jauh.set_meta("harvest_jauh_sampai", Time.get_ticks_msec() / 1000.0 + sela + 0.08)
				_tanda_ketukan_alat(jauh)
		elif oleh == str(NetworkManager.user_id):
			_tanda_ketukan_alat(_pemain_tempatan())
	var mayat = _mayat_server.get(id)
	if mayat != null and is_instance_valid(mayat):
		if mayat.has_method("set_baki_server"):
			mayat.call("set_baki_server", baki)
		if oleh_kapal:
			if mayat.has_method("kesan_ketuk_kapal_server"):
				mayat.call("kesan_ketuk_kapal_server")
		elif mayat.has_method("kesan_ketuk_server"):
			mayat.call("kesan_ketuk_server")
		if baki <= 0:
			if mayat.has_method("kesan_hancur_server"):
				mayat.call("kesan_hancur_server")
			_buang_mayat_server(id)
			_sentuh_mayat.erase(id)
			return
	if baki <= 0:
		_sentuh_mayat.erase(id)
		return
	if oleh == str(NetworkManager.user_id):
		_sentuh_mayat[id] = Time.get_ticks_msec() / 1000.0 + sela + 0.05

## Peristiwa mayat GalaxyFish tamat masa (5 minit) daripada server: buang
## cermin untuk semua pemain. Klien hanya ikut arahan server.
func _main_kesan_mayat_luput(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0":
		return
	_buang_mayat_server(id)

## Cermin mayat milik server: scene dan rupa (termasuk animasi Lebah), posisi,
## rotasi dan apungan sama, tetapi tidak boleh di-harvest tempatan.
func _spawn_mayat_server(id: String, pos: Vector2, rot: float, jumlah_harvest: int = 0, baki: int = -1, sela: float = 1.0, scene_path: String = "", rupa: Dictionary = {}) -> void:
	if _mayat_server.has(id) and is_instance_valid(_mayat_server[id]):
		return
	var scene: PackedScene = null
	if scene_path != "" and ResourceLoader.exists(scene_path):
		scene = load(scene_path) as PackedScene
	if scene == null:
		scene = MAYAT_GALAXY_SCENE
	var mayat := scene.instantiate() as Node2D
	if mayat == null:
		return
	mayat.name = "MayatServer_%s" % id
	mayat.set_meta("dari_server", true)
	mayat.set_meta("id_mayat_server", id)
	if jumlah_harvest > 0 and mayat.get("jumlah_harvest") != null:
		mayat.set("jumlah_harvest", jumlah_harvest)
	if sela > 0.0 and mayat.get("sela_harvest") != null:
		mayat.set("sela_harvest", sela)
	var ysort := get_parent().get_node_or_null("Y_Sort_Container")
	if ysort == null:
		ysort = get_parent()
	ysort.add_child(mayat)
	if baki >= 0 and mayat.has_method("set_baki_server"):
		mayat.call("set_baki_server", baki)
	mayat.global_position = pos
	mayat.global_rotation = rot
	if not rupa.is_empty() and mayat.has_method("pakai_rupa_server"):
		mayat.call("pakai_rupa_server", rupa)
	# Salinan visual sahaja: kelompok Mayat dan pengesan dimatikan supaya
	# gerudi/pemain tidak boleh harvest mayat ini secara tempatan.
	if mayat.is_in_group("Mayat"):
		mayat.remove_from_group("Mayat")
	# Kumpulan khas radar untuk cermin mayat server: masih dipaparkan sebagai
	# mayat (oren) tanpa membolehkan harvest tempatan.
	if not mayat.is_in_group("MayatServer"):
		mayat.add_to_group("MayatServer")
	if mayat is Area2D:
		mayat.set_deferred("monitoring", false)
		mayat.set_deferred("monitorable", false)
		(mayat as Area2D).collision_layer = 0
		(mayat as Area2D).collision_mask = 0
	# Kekalkan _process untuk animasi mayat Lebah; harvest cermin tetap
	# dimatikan oleh meta dari_server.
	mayat.set_process(true)
	mayat.set_physics_process(false)
	AnimasiMasukRef.mainkan(mayat, AnimasiMasukRef.JENIS_MAYAT)
	_mayat_server[id] = mayat

func _buang_mayat_server(id: String) -> void:
	var nod = _mayat_server.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_mayat_server.erase(id)
	_sentuh_mayat.erase(id)
	_mayat_state_terakhir.erase(id)
	_masa_papar_jauh.erase("mayat|%s" % id)

## Segerakkan senarai mayat daripada snapshot dunia server (join lewat /
## reconnect / buang mayat yang sudah tiada). Elak pendua ikut id.
func _segerakkan_mayat(senarai: Array) -> void:
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0" or wujud.has(id):
			continue
		wujud[id] = true
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var baki := int(item.get("baki", -1))
		var sela := float(item.get("sela_harvest", 1.0))
		if baki == 0:
			_buang_mayat_server(id)
			_catat_item(true, not _objek_dekat(pos))
			continue
		var baru: bool = not _mayat_server.has(id) or not is_instance_valid(_mayat_server[id])
		if baru:
			var rupa = item.get("rupa", {})
			_spawn_mayat_server(id, pos, rot, int(item.get("jumlah_harvest", 0)), baki, sela, str(item.get("scene_path", "")), rupa if typeof(rupa) == TYPE_DICTIONARY else {})
			_mayat_state_terakhir[id] = {"baki": baki, "sela": sela}
			_catat_item(true, not _objek_dekat(pos))
		else:
			var lama: Dictionary = _mayat_state_terakhir.get(id, {})
			var sama: bool = int(lama.get("baki", -999999)) == baki and is_equal_approx(float(lama.get("sela", -1.0)), sela)
			if sama:
				_catat_item(false, not _objek_dekat(pos), true)
				continue
			var mayat = _mayat_server[id]
			if baki >= 0 and mayat.has_method("set_baki_server"):
				mayat.call("set_baki_server", baki)
			if sela > 0.0 and mayat.get("sela_harvest") != null:
				mayat.set("sela_harvest", sela)
			_mayat_state_terakhir[id] = {"baki": baki, "sela": sela}
			_catat_item(true, not _objek_dekat(pos))
	for id in _mayat_server.keys():
		if not wujud.has(id):
			_buang_mayat_server(str(id))

## Cermin kapal lombong pemain jauh: kapal muncul bila alat lombong hidup
## (pemain sedang memandu kapal), dan hilang bila pemain berhenti melombong.
func _lombong_berjalan_kaki(l: Dictionary) -> bool:
	if not bool(l.get("hidup", false)) or not bool(l.get("menyentuh", false)):
		return false
	if str(l.get("warna", "")) != "" or str(l.get("warna_alur", "")) != "":
		return false
	if not bool(l.get("alat", true)):
		return false
	return int(l.get("meteorit", 0)) != 0

func _kemas_kini_lombong_jauh(id: String, nod: Node2D) -> void:
	var l: Dictionary = _lombong_jauh.get(id, {})
	if nod != null and is_instance_valid(nod):
		nod.set_meta("lombong_jauh_aktif", _lombong_berjalan_kaki(l))
	# Part 5: kapal authoritatif datang daripada snapshot "kapal" server.
	# Cermin lama hanya untuk keserasian bila tiada kapal server.
	if not _kapal_server.is_empty():
		return
	# Kapal lombong cermin hanya untuk pemain yang memandu kapal: keadaannya
	# ada warna gerudi ("warna") dan medan meteorit tiada / 0. Pemain berjalan
	# kaki yang melombong meteorit tidak memakai kapal.
	var guna_kapal := bool(l.get("hidup", false)) and str(l.get("warna", "")) != "" or (bool(l.get("hidup", false)) and str(l.get("warna_alur", "")) != "")
	var hidup := guna_kapal
	var menyentuh := bool(l.get("menyentuh", false))
	var warna := str(l.get("warna", ""))
	var warna_alur := str(l.get("warna_alur", ""))
	var kapal = _kapal_jauh.get(id)
	if not hidup:
		if kapal != null and is_instance_valid(kapal):
			kapal.queue_free()
		_kapal_jauh.erase(id)
		return
	if kapal == null or not is_instance_valid(kapal):
		kapal = KAPAL_LOMBONG_SCENE.instantiate() as Node2D
		if kapal == null:
			return
		kapal.name = "KapalJauh_%s" % id
		kapal.set_meta("dari_server", true)
		kapal.set_meta("id_jauh", id)
		var ysort := get_parent().get_node_or_null("Y_Sort_Container")
		if ysort == null:
			ysort = get_parent()
		ysort.add_child(kapal)
		_kapal_jauh[id] = kapal
	if kapal.has_method("set_keadaan_lombong"):
		kapal.call("set_keadaan_lombong", true, menyentuh, warna, warna_alur)
	# Kapal ikut posisi dan putaran pemain yang memandunya.
	kapal.global_position = nod.global_position
	var badan = kapal.get_node_or_null("Badan")
	if badan is Node2D:
		(badan as Node2D).rotation = nod.rotation

## Snapshot beg server: cipta/kemas kini/buang nod BegBarang tempatan.
func _on_beg_update(data: Dictionary) -> void:
	if typeof(data.get("beg", null)) != TYPE_ARRAY:
		return
	var wujud: Dictionary = {}
	for item in data.get("beg", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id_srv := int(item.get("id", 0))
		if id_srv <= 0:
			continue
		var id := str(id_srv)
		wujud[id] = true
		var beg = _beg_server.get(id)
		if beg == null or not is_instance_valid(beg):
			var ibu: Node = get_parent()
			if ibu == null:
				continue
			var ysort := ibu.get_node_or_null("Y_Sort_Container")
			if ysort != null:
				ibu = ysort
			beg = BEG_BARANG_SCRIPT.new()
			beg.name = "BegBarang_%s" % id
			beg.set_meta("id_server", id_srv)
			beg.set_meta(LapisanRef.META_ID_LAPISAN, maxi(0, int(item.get("id_lapisan", 0))))
			ibu.add_child(beg)
			_beg_server[id] = beg
		if beg.has_method("pakai_state_beg_server"):
			beg.call("pakai_state_beg_server", item)
		if beg is Node2D:
			LapisanRef.atur_z_pada_posisi(beg as Node2D)
	for id in _beg_server.keys():
		if wujud.has(id):
			continue
		var lama = _beg_server[id]
		if lama != null and is_instance_valid(lama):
			lama.queue_free()
		_beg_server.erase(id)

func _terapkan_kapal_item(id: String, _id_srv: int, item: Dictionary, kapal: Node2D) -> void:
	var paksa_snap := _dalam_snap_entiti() or bool(item.get("snap", false))
	if paksa_snap or not kapal.has_meta("id_server_snap_done"):
		kapal.set_meta("snap_kapal", true)
		kapal.set_meta("id_server_snap_done", true)
	if kapal.has_method("pakai_state_kapal_server"):
		kapal.call("pakai_state_kapal_server", item)
	if kapal.has_meta("snap_kapal"):
		kapal.remove_meta("snap_kapal")
	# Simpan id penunggang untuk letak label nama semasa dalam kapal.
	kapal.set_meta("penunggang_id", str(item.get("penunggang", "")))
	_kapal_item_terakhir[id] = item

func _kunci_pos(pos: Vector2) -> String:
	return "%d,%d" % [int(round(pos.x * 100.0)), int(round(pos.y * 100.0))]

func _kesan_state_boleh_skip(data: Dictionary) -> bool:
	var jenis := str(data.get("kesan", ""))
	if not JENIS_STATE_CULL.has(jenis):
		return false
	var ada_pos: bool = data.has("x") or data.has("y")
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kunci := jenis + "|" + _kunci_pos(pos)
	var dekat: bool = _objek_dekat(pos) if ada_pos else true
	if _paksa_apply_kesan.has(kunci):
		_paksa_apply_kesan.erase(kunci)
		_kesan_state_terakhir[kunci] = data
		_catat_item(true, not dekat)
		return false
	var lama = _kesan_state_terakhir.get(kunci, null)
	if lama != null and lama == data:
		_catat_item(false, not dekat, true)
		return true
	if ada_pos and not dekat:
		if not _boleh_papar_jauh("kesan|" + kunci, pos):
			_kesan_state_terakhir[kunci] = data
			_kesan_state_tertunda[kunci] = data
			_catat_item(false, true, false)
			return true
	_kesan_state_terakhir[kunci] = data
	_catat_item(true, not dekat)
	return false

func _proses_kesan_state_tertunda() -> void:
	if _kesan_state_tertunda.is_empty():
		return
	var sekarang := Time.get_ticks_msec()
	for kunci in _kesan_state_tertunda.keys():
		var data = _kesan_state_tertunda[kunci]
		if typeof(data) != TYPE_DICTIONARY:
			_kesan_state_tertunda.erase(kunci)
			continue
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var kunci_s := str(kunci)
		var kunci_timer := "kesan|" + kunci_s
		var tiba := sekarang >= int(_masa_papar_jauh.get(kunci_timer, 0))
		if not _objek_dekat(pos) and not tiba:
			continue
		_kesan_state_tertunda.erase(kunci)
		_masa_papar_jauh[kunci_timer] = sekarang + int(SELANG_PAPARAN_JAUH * 1000.0)
		_paksa_apply_kesan[kunci_s] = true
		_kesan_state_terakhir.erase(kunci_s)
		_on_kesan_update(data)

func _proses_kapal_tertunda() -> void:
	if _kapal_tertunda.is_empty():
		return
	for kid in _kapal_tertunda.keys():
		var id := str(kid)
		var item = _kapal_tertunda[kid]
		var kapal = _kapal_server.get(id)
		if typeof(item) != TYPE_DICTIONARY or kapal == null or not is_instance_valid(kapal) or _kapal_hapus_id.has(id):
			_kapal_tertunda.erase(kid)
			continue
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		if not _boleh_papar_jauh("kapal|%s" % id, pos):
			continue
		_kapal_tertunda.erase(kid)
		_terapkan_kapal_item(id, int(item.get("id", 0)), item, kapal)
		_catat_item(true, not _objek_dekat(pos))

func _on_kapal_update(data: Dictionary) -> void:
	_catat_snapshot()
	var senarai = data.get("kapal", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	if not _kapal_server.is_empty() and not _kapal_jauh.is_empty():
		for kid in _kapal_jauh.keys():
			var lama_jauh = _kapal_jauh[kid]
			if lama_jauh != null and is_instance_valid(lama_jauh):
				lama_jauh.queue_free()
		_kapal_jauh.clear()
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id_srv := int(item.get("id", 0))
		if id_srv <= 0:
			continue
		var id := str(id_srv)
		if _kapal_hapus_id.has(id):
			_katup_kapal_dipadam(id)
			continue
		wujud[id] = true
		var kapal = _kapal_server.get(id)
		var baru: bool = kapal == null or not is_instance_valid(kapal)
		if baru:
			var jenis := str(item.get("jenis", "kapal_kecil"))
			var adegan: PackedScene = KAPAL_LOMBONG_SCENE if jenis == "kapal_lombong" else KAPAL_KECIL_SCENE
			kapal = adegan.instantiate() as Node2D
			if kapal == null:
				continue
			kapal.set_meta("id_server", id_srv)
			# Semua kapal multiplayer terbuka untuk semua pemain: setiap klien
			# pegang nod tempatan yang boleh dipandu/diguna, bukan cermin visual.
			var induk: Node = get_parent()
			if induk == null:
				kapal.queue_free()
				continue
			induk.add_child(kapal)
			kapal.global_position = Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
			_kapal_server[id] = kapal
			_masa_papar_jauh.erase("kapal|%s" % id)
		var dekat := _objek_dekat(Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0))))
		if not baru:
			var lama = _kapal_item_terakhir.get(id, null)
			if lama != null and lama == item:
				_kapal_tertunda.erase(id)
				_catat_item(false, not dekat, true)
				continue
			# Kapal jauh yang berubah dikemas kini jarang; kapal dekat/own kekal
			# kadar penuh dan bug 21 (gerakan kapal klien) tidak diubah.
			if not dekat and not _dalam_snap_entiti() and not bool(item.get("snap", false)):
				if not _boleh_papar_jauh("kapal|%s" % id, Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))):
					_kapal_tertunda[id] = item
					_catat_item(false, true, false)
					continue
		_terapkan_kapal_item(id, id_srv, item, kapal)
		_catat_item(true, not dekat)
	for id in _kapal_server.keys():
		if not wujud.has(id):
			var lama = _kapal_server[id]
			if lama != null and is_instance_valid(lama):
				lama.queue_free()
			_kapal_server.erase(id)
			_kapal_item_terakhir.erase(id)
			_kapal_tertunda.erase(id)
			_masa_papar_jauh.erase("kapal|%s" % str(id))

func _katup_kapal_dipadam(id: String) -> void:
	var mati = _kapal_server.get(id)
	if mati != null and is_instance_valid(mati):
		mati.queue_free()
	_kapal_server.erase(id)
	_kapal_item_terakhir.erase(id)
	_kapal_tertunda.erase(id)
	_masa_papar_jauh.erase("kapal|%s" % id)

func _slot_equip_sama(a: Dictionary, b: Dictionary, slots: Array) -> bool:
	for s in slots:
		if str(a.get(s, "")) != str(b.get(s, "")):
			return false
	return true

func _on_kesan_update(data: Dictionary) -> void:
	var jenis := str(data.get("kesan", ""))
	if _kesan_state_boleh_skip(data):
		return
	if jenis == "equip_dura":
		var pemain_ed := _pemain_tempatan()
		if pemain_ed != null:
			# Snapshot equipment server mengesahkan model inventori baharu;
			# inventory_dikemaskini di bawah tidak boleh padam slot yang dipulihkan.
			pemain_ed.set_meta("equip_dipindah", true)
			if data.has("equip_rev"):
				_equip_rev = int(data.get("equip_rev", _equip_rev))
			# Kemas kini slot hanya bila berubah (item patah/tukar). Drain
			# durability biasa tidak boleh reset pistol atau auto-fire.
			var tw_baru = data.get("tool_weapon", null)
			if typeof(tw_baru) == TYPE_DICTIONARY \
					and not _slot_equip_sama(EquipSenjataRef.slot_items(pemain_ed), tw_baru, EquipSenjataRef.SLOTS):
				EquipSenjataRef.set_slot_items(pemain_ed, tw_baru)
			var per_baru = data.get("peralatan", null)
			if typeof(per_baru) == TYPE_DICTIONARY \
					and not _slot_equip_sama(EquipAuroraRef.slot_items(pemain_ed), per_baru, EquipAuroraRef.SLOTS):
				EquipAuroraRef.set_slot_items(pemain_ed, per_baru)
			if data.has("aurora") and int(data.get("aurora", 0)) != EquipAuroraRef.mask_aktif(pemain_ed):
				EquipAuroraRef.set_mask(pemain_ed, int(data.get("aurora", 0)))
			if typeof(data.get("tool_weapon_uid", null)) == TYPE_DICTIONARY:
				EquipSenjataRef.pakai_uid_map(pemain_ed, data.get("tool_weapon_uid", {}))
			if typeof(data.get("tool_weapon_upgrade", null)) == TYPE_DICTIONARY:
				EquipSenjataRef.pakai_upgrade_map(pemain_ed, data.get("tool_weapon_upgrade", {}))
			if typeof(data.get("peralatan_uid", null)) == TYPE_DICTIONARY:
				EquipAuroraRef.pakai_uid_map(pemain_ed, data.get("peralatan_uid", {}))
			DurabilityRef.pakai_equip_dura(pemain_ed, data.get("equip_dura", {}))
			var inv_ed = get_node_or_null("/root/InventoryManager")
			if inv_ed != null and inv_ed.has_signal("inventory_dikemaskini"):
				inv_ed.emit_signal("inventory_dikemaskini")
		return
	if jenis == "bunyi":
		_main_kesan_bunyi(data)
		return
	if jenis == "kapal_lombong":
		# Bunyi gerudi gelung kapal diurus oleh MiningShipActual.
		return
	if jenis == "kapal_lombong_mob":
		_main_kesan_kapal_lombong_mob(data)
		return
	if jenis == "kerosakan":
		_main_kesan_kerosakan(data)
		return
	if jenis == "status_popup":
		_main_kesan_status_popup(data)
		return
	if jenis == "respawn":
		_main_kesan_respawn(data)
		return
	if jenis == "kapal_kerosakan":
		_main_kesan_kapal_kerosakan(data)
		return
	if jenis == "lendir_muncul":
		_main_kesan_lendir_muncul(data)
		return
	if jenis == "lendir_pecah":
		_main_kesan_lendir_pecah(data)
		return
	if jenis == "ratu_sengat":
		_main_kesan_ratu_sengat(data)
		return
	if jenis == "ratu_sengat_luput":
		_main_kesan_ratu_sengat_luput(data)
		return
	if jenis == "lebah_sengat_kena":
		_main_kesan_lebah_sengat_kena(data)
		return
	if jenis == "lombong":
		_main_kesan_lombong(data)
		return
	if jenis == "ikan_mati_mula":
		_main_kesan_ikan_mati_mula(data)
		return
	if jenis == "musuh_mati":
		_main_kesan_musuh_mati(data)
		return
	if jenis == "mayat_muncul":
		_main_kesan_mayat_muncul(data)
		return
	if jenis == "mayat_harvest":
		_main_kesan_mayat_harvest(data)
		return
	if jenis == "mayat_luput":
		_main_kesan_mayat_luput(data)
		return
	if jenis == "drone_shot":
		_main_kesan_drone_shot(data)
		return
	if jenis == "drone_peluru":
		_main_kesan_drone_peluru(data)
		return
	if jenis == "drone_hit":
		_main_kesan_drone_hit(data)
		return
	if jenis == "drone_luput":
		_main_kesan_drone_luput(data)
		return
	if jenis == "gun_shot":
		_main_kesan_gun_shot(data)
		return
	if jenis == "gun_peluru":
		_main_kesan_drone_peluru(data)
		return
	if jenis == "gun_hit":
		_main_kesan_drone_hit(data)
		return
	if jenis == "gun_luput":
		_main_kesan_drone_luput(data)
		return
	if jenis == "ship_shot":
		_main_kesan_ship_shot(data)
		return
	if jenis == "ship_peluru":
		_main_kesan_ship_peluru(data)
		return
	if jenis == "ship_hit":
		_main_kesan_ship_hit(data)
		return
	if jenis == "ship_luput":
		_main_kesan_ship_luput(data)
		return
	if jenis == "sarang_harvest":
		_main_kesan_sarang_harvest(data)
		return
	if jenis == "konsol_harvest":
		_main_kesan_konsol_harvest(data)
		return
	if jenis == "lapisan_kawasan":
		_main_kesan_lapisan_kawasan(data)
		return
	if jenis == "gate":
		_on_kesan_gate(data)
		return
	if jenis == "kapal_naik" or jenis == "kapal_keluar":
		_on_kesan_kapal(data)
		return
	if jenis == "kapal_scrap":
		_on_kesan_kapal_scrap(data)
		return
	if jenis == "kapal_hapus":
		_main_kesan_kapal_hapus(data)
		return
	if jenis == "kapal_scrap_siap":
		_on_kesan_kapal_scrap_siap(data)
		return
	if jenis == "inverter_hapus":
		_main_kesan_inverter_hapus(data)
		return
	if jenis == "inverter_bina":
		_main_kesan_inverter_bina(data)
		return
	if jenis == "inverter_plan":
		_main_kesan_inverter_plan(data)
		return
	if jenis == "inverter_plan_hapus":
		_main_kesan_inverter_plan_hapus(data)
		return
	if jenis == "solar_bina":
		_main_kesan_solar_bina(data)
		return
	if jenis == "solar_hp":
		_main_kesan_solar_hp(data)
		return
	if jenis == "solar_hapus":
		_main_kesan_solar_hapus(data)
		return
	if jenis == "solar_plan":
		_main_kesan_solar_plan(data)
		return
	if jenis == "solar_plan_hapus":
		_main_kesan_solar_plan_hapus(data)
		return
	if jenis == "smelter_plan":
		_main_kesan_smelter_plan(data)
		return
	if jenis == "smelter_plan_hapus":
		_main_kesan_smelter_plan_hapus(data)
		return
	if jenis == "oxygen_diffuser_plan":
		_main_kesan_oxygen_diffuser_plan(data)
		return
	if jenis == "oxygen_diffuser_plan_hapus":
		_main_kesan_oxygen_diffuser_plan_hapus(data)
		return
	if jenis == "oxygen_diffuser_bina":
		_main_kesan_oxygen_diffuser_bina(data)
		return
	if jenis == "oxygen_diffuser_hapus":
		_main_kesan_oxygen_diffuser_hapus(data)
		return

	if jenis == "bee_hive_plan":
		_main_kesan_bee_hive_plan(data)
		return
	if jenis == "bee_hive_plan_hapus":
		_main_kesan_bee_hive_plan_hapus(data)
		return
	if jenis == "bee_hive_bina":
		_main_kesan_bee_hive_bina(data)
		return
	if jenis == "bee_hive_hapus":
		_main_kesan_bee_hive_hapus(data)
		return

	if jenis == "bee_hive_tugas":
		_main_kesan_bee_hive_tugas(data)
		return
	if jenis == "charging_station_plan":
		_main_kesan_charging_station_plan(data)
		return
	if jenis == "charging_station_plan_hapus":
		_main_kesan_charging_station_plan_hapus(data)
		return
	if jenis == "fabricator_plan":
		_main_kesan_fabricator_plan(data)
		return
	if jenis == "fabricator_plan_hapus":
		_main_kesan_fabricator_plan_hapus(data)
		return
	if jenis == "kitchen_plan":
		_main_kesan_kitchen_plan(data)
		return
	if jenis == "kitchen_plan_hapus":
		_main_kesan_kitchen_plan_hapus(data)
		return
	if jenis == "charging_station_bina":
		_main_kesan_charging_station_bina(data)
		return
	if jenis == "fabricator_bina":
		_main_kesan_fabricator_bina(data)
		return
	if jenis == "inverter_hp":
		_main_kesan_inverter_hp(data)
		return
	if jenis == "smelter_bina":
		_main_kesan_smelter_bina(data)
		return
	if jenis == "smelter_hapus":
		_main_kesan_smelter_hapus(data)
		return
	if jenis == "smelter_state":
		_main_kesan_smelter_state(data)
		return
	if jenis == "smelter_hp":
		_main_kesan_smelter_hp(data)
		return
	if jenis == "charging_station_hp":
		_main_kesan_charging_station_hp(data)
		return
	if jenis == "charging_station_hapus":
		_main_kesan_charging_station_hapus(data)
		return
	if jenis == "fabricator_state":
		_main_kesan_fabricator_state(data)
		return
	if jenis == "fabricator_hp":
		_main_kesan_fabricator_hp(data)
		return
	if jenis == "fabricator_hapus":
		_main_kesan_fabricator_hapus(data)
		return
	if jenis == "upgrade_station_plan":
		_main_kesan_upgrade_station_plan(data)
		return
	if jenis == "upgrade_station_plan_hapus":
		_main_kesan_upgrade_station_plan_hapus(data)
		return
	if jenis == "upgrade_station_bina":
		_main_kesan_upgrade_station_bina(data)
		return
	if jenis == "upgrade_station_hp":
		_main_kesan_upgrade_station_hp(data)
		return
	if jenis == "upgrade_station_hapus":
		_main_kesan_upgrade_station_hapus(data)
		return
	if jenis == "upgrade_station_hasil":
		_main_kesan_upgrade_station_hasil(data)
		return
	if jenis == "kitchen_bina":
		_main_kesan_kitchen_bina(data)
		return
	if jenis == "kitchen_state":
		_main_kesan_kitchen_state(data)
		return
	if jenis == "kitchen_hp":
		_main_kesan_kitchen_hp(data)
		return
	if jenis == "kitchen_hapus":
		_main_kesan_kitchen_hapus(data)
		return
	if jenis == "storage_plan":
		_main_kesan_storage_plan(data)
		return
	if jenis == "storage_plan_hapus":
		_main_kesan_storage_plan_hapus(data)
		return
	if jenis == "storage_bina":
		_main_kesan_storage_bina(data)
		return
	if jenis == "storage_state":
		_main_kesan_storage_state(data)
		return
	if jenis == "storage_hp":
		_main_kesan_storage_hp(data)
		return
	if jenis == "storage_hapus":
		_main_kesan_storage_hapus(data)
		return
	if jenis == "turret_plan":
		_main_kesan_turret_plan(data)
		return
	if jenis == "turret_plan_hapus":
		_main_kesan_turret_plan_hapus(data)
		return
	if jenis == "turret_bina":
		_main_kesan_turret_bina(data)
		return
	if jenis == "turret_hp":
		_main_kesan_turret_hp(data)
		return
	if jenis == "turret_hapus":
		_main_kesan_turret_hapus(data)
		return
	if jenis == "turret_state":
		_main_kesan_turret_state(data)
		return
	if jenis == "turret_shot":
		_main_kesan_turret_shot(data)
		return
	if jenis == "turret_peluru":
		_main_kesan_turret_peluru(data)
		return
	if jenis == "turret_hit":
		_main_kesan_turret_hit(data)
		return
	if jenis == "turret_luput":
		_main_kesan_turret_luput(data)
		return
	if jenis == "research_plan":
		_main_kesan_research_plan(data)
		return
	if jenis == "research_plan_hapus":
		_main_kesan_research_plan_hapus(data)
		return
	if jenis == "research_bina":
		_main_kesan_research_bina(data)
		return
	if jenis == "research_hp":
		_main_kesan_research_hp(data)
		return
	if jenis == "research_hapus":
		_main_kesan_research_hapus(data)
		return
	if jenis == "research_state":
		_main_kesan_research_state(data)
		return
	if jenis == "research_storage_state":
		_main_kesan_research_storage_state(data)
		return
	if jenis == "research_storage_ralat":
		_main_kesan_research_storage_ralat(data)
		return
	if jenis == "research_ralat":
		_main_kesan_research_ralat(data)
		return
	if jenis == "research_mula":
		_main_kesan_research_mula(data)
		return
	if jenis == "research_selesai":
		_main_kesan_research_selesai(data)
		return
	if jenis == "factory_plan":
		_main_kesan_factory_plan(data)
		return
	if jenis == "factory_plan_hapus":
		_main_kesan_factory_plan_hapus(data)
		return
	if jenis == "factory_bina":
		_main_kesan_factory_bina(data)
		return
	if jenis == "factory_hp":
		_main_kesan_factory_hp(data)
		return
	if jenis == "factory_hapus":
		_main_kesan_factory_hapus(data)
		return
	if jenis == "factory_state":
		_main_kesan_factory_state(data)
		return
	if jenis == "factory_ralat":
		_main_kesan_factory_ralat(data)
		return
	if jenis == "perabot_putar":
		_main_kesan_perabot_putar(data)
		return
	if jenis == "kapal_upgrade_ralat" or jenis == "kapal_upgrade_siap":
		_main_kesan_kapal_upgrade(data)
		return

func _main_kesan_research_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("ResearchTable"):
				return
	var preview_scene := load("res://scene/level_3/build_system/research_table/ResearchTable_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_research_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if _laluan_rancangan(r).contains("ResearchTable") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_research_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("ResearchTable"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var meja := scene.instantiate() as Node2D
	meja.set_meta("server_spawned", true)
	induk.add_child(meja)
	meja.global_position = pos
	JADUAL.guna_putaran(meja, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	var hpmax := int(data.get("hp_maks", hp_val))
	if hpmax < 1:
		hpmax = maxi(2, hp_val)
	meja.set_meta("hp_serangan", hp_val)
	meja.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var research_script = load("res://scene/level_3/build_system/research_table/ResearchTable_Actual.gd")
	if bahan_script != null and research_script != null and research_script.has_method("kos_bina_data"):
		var kos := []
		for d in research_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), meja, -1)

func _main_kesan_research_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if data.has("hp_maks"):
			s.set_meta("hp_sasaran_maks", maxi(int(data.get("hp_maks", hp)), hp))
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", maxi(hp, 2)))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_research_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var research_script = load("res://scene/level_3/build_system/research_table/ResearchTable_Actual.gd")
			if bahan_script != null and research_script != null and research_script.has_method("kos_bina_data"):
				var kos := []
				for d in research_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_research_state(data: Dictionary) -> void:
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if s.has_method("pakai_keadaan_research"):
			s.call("pakai_keadaan_research", data)

func _main_kesan_research_storage_state(data: Dictionary) -> void:
	var senarai = data.get("senarai", [])
	if not (senarai is Array):
		return
	var unlock_aktif := false
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and bool(e.get("unlock", false)):
			unlock_aktif = true
			break
	BahanBinaan.mp_storage_unlock = unlock_aktif
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if s.has_method("pakai_keadaan_research_storage"):
			s.call("pakai_keadaan_research_storage", senarai)

func _main_kesan_research_storage_ralat(data: Dictionary) -> void:
	var mesej := str(data.get("mesej", ""))
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if s.has_method("research_storage_ralat"):
			s.call("research_storage_ralat", mesej)

func _main_kesan_research_ralat(data: Dictionary) -> void:
	var mesej := str(data.get("mesej", ""))
	for s in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if s.has_method("research_ralat"):
			s.call("research_ralat", mesej)

func _main_kesan_research_mula(_data: Dictionary) -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan"):
		sfx.mainkan("menu_kajian", -7.0)

func _main_kesan_research_selesai(_data: Dictionary) -> void:
	pass

func _main_kesan_factory_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("SpaceFactory"):
				return
	var preview_scene := load("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryPreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_factory_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if _laluan_rancangan(r).contains("SpaceFactory") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_factory_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("SpaceFactory"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			if data.has("hologram"):
				_main_kesan_factory_state(data)
			return
	var scene := load("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var kilang := scene.instantiate() as Node2D
	kilang.set_meta("server_spawned", true)
	induk.add_child(kilang)
	kilang.global_position = pos
	JADUAL.guna_putaran(kilang, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	var hpmax := int(data.get("hp_maks", hp_val))
	if hpmax < 1:
		hpmax = maxi(2, hp_val)
	kilang.set_meta("hp_serangan", hp_val)
	kilang.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	if bahan_script != null and kilang.has_method("kos_bina"):
		var kos := []
		for d in kilang.call("kos_bina"):
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": d.get("ikon"), "diperlukan": int(d.get("diperlukan", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), kilang, -1)
	if data.has("hologram"):
		_main_kesan_factory_state(data)

func _main_kesan_factory_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if data.has("hp_maks"):
			s.set_meta("hp_sasaran_maks", maxi(int(data.get("hp_maks", hp)), hp))
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", maxi(hp, 2)))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_factory_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			if bahan_script != null and s.has_method("kos_bina"):
				var kos := []
				for d in s.call("kos_bina"):
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": d.get("ikon"), "diperlukan": int(d.get("diperlukan", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_factory_state(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for s in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		if s.has_method("pakai_state_factory"):
			s.call("pakai_state_factory", data)

func _main_kesan_factory_ralat(data: Dictionary) -> void:
	var mesej := str(data.get("mesej", ""))
	for s in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if s.has_method("factory_ralat"):
			s.call("factory_ralat", mesej)

## Mesej upgrade Small Spaceship daripada server: ralat atau berjaya.
## Dihantar terus kepada Space Factory yang membuka panel upgrade.
func _main_kesan_kapal_upgrade(data: Dictionary) -> void:
	if str(data.get("kesan", "")) in ["", "kapal_upgrade_siap", "kapal_upgrade_ralat"]:
		var berjaya := str(data.get("kesan", "")) == "kapal_upgrade_siap"
		var mesej := str(data.get("mesej", ""))
		for kilang in get_tree().get_nodes_in_group("SpaceFactory"):
			if not is_instance_valid(kilang):
				continue
			if kilang.has_method("terima_hasil_upgrade_kapal"):
				kilang.call("terima_hasil_upgrade_kapal", berjaya, mesej)

func _main_kesan_inverter_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Buang rancangan (plan) yang sepadan, jika ada.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			# r ialah preview perabot itu sendiri, bukan parentnya.
			r.queue_free()
	# Elak duplikasi jika inverter sudah wujud (termasuk nod queue_free).
	for inv in get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(inv) or not (inv is Node2D) or inv.is_queued_for_deletion():
			continue
		if (inv as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var inv := scene.instantiate() as Node2D
	inv.set_meta("server_spawned", true)
	induk.add_child(inv)
	inv.global_position = pos
	JADUAL.guna_putaran(inv, int(data.get("rotasi", data.get("rot", 0))))
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	# Popup -1 untuk bahan (sama seperti singleplayer).
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	if bahan_script != null:
		var kos := []
		var inv_script = load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.gd")
		if inv_script != null and inv_script.has_method("kos_bina_data"):
			for d in inv_script.kos_bina_data():
				var ikon = null
				var ipath := str(d.get("ikon_path", ""))
				if ipath != "":
					ikon = load(ipath)
				kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), inv, -1)

func _main_kesan_inverter_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Elak duplikasi (termasuk nod yang sedang queue_free).
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var preview_scene := load("res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	# Aktifkan rancangan (plan) tanpa bunyi.
	var ok := false
	if preview.get("rancangan") != null:
		var r = preview.get("rancangan")
		if r != null and r.has_method("mulakan"):
			ok = bool(r.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_solar_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("SolarModule"):
				return
	var preview_scene := load("res://scene/level_3/build_system/SolarModule/SolarModulePreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	# Aktifkan plan (hijau, boleh ditekan) tanpa bunyi dan tanpa hantar semula ke server.
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_solar_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("SolarModule") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_smelter_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Smelter"):
				return
	var preview_scene := load("res://scene/level_3/build_system/smelter/Smelter_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_smelter_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("Smelter") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_charging_station_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("ChargingStation"):
				return
	var preview_scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationPreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_charging_station_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("ChargingStation") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_fabricator_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Fabricator"):
				return
	var preview_scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_fabricator_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("Fabricator") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_upgrade_station_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("UpgradeStation"):
				return
	var preview_scene := load("res://scene/level_3/build_system/upgrade_station/UpgradeStation_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_upgrade_station_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("UpgradeStation") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_upgrade_station_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("UpgradeStation"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("UpgradeStation"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/upgrade_station/UpgradeStation_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var stesen := scene.instantiate() as Node2D
	stesen.set_meta("server_spawned", true)
	induk.add_child(stesen)
	stesen.global_position = pos
	JADUAL.guna_putaran(stesen, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	stesen.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	stesen.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var stesen_script = load("res://scene/level_3/build_system/upgrade_station/upgrade_station_actual.gd")
	if bahan_script != null and stesen_script != null and stesen_script.has_method("kos_bina_data"):
		var kos := []
		for d in stesen_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), stesen, -1)

func _main_kesan_upgrade_station_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("UpgradeStation"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_upgrade_station_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("UpgradeStation"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var stesen_script = load("res://scene/level_3/build_system/upgrade_station/upgrade_station_actual.gd")
			if bahan_script != null and stesen_script != null and stesen_script.has_method("kos_bina_data"):
				var kos := []
				for d in stesen_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_upgrade_station_hasil(data: Dictionary) -> void:
	var pemain := get_tree().get_first_node_in_group("Player") as Node
	if pemain != null and bool(pemain.get_meta("local", false)):
		pemain.set_meta("upgrade_station_mesej", str(data.get("mesej", "")))
	for s in get_tree().get_nodes_in_group("UpgradeStation"):
		if is_instance_valid(s) and s.has_method("_kemas_kini_ui"):
			s.call("_kemas_kini_ui")

func _main_kesan_kitchen_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("Kitchen"):
				return
	var preview_scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_kitchen_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if _laluan_rancangan(r).contains("Kitchen") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_storage_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Storage"):
				return
	var preview_scene := load("res://scene/level_3/build_system/storage/Storage_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_storage_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("Storage") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_storage_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Storage"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			if s.has_method("pakai_keadaan_storan"):
				s.call("pakai_keadaan_storan", data.get("simpanan", []))
			return
	var scene := load("res://scene/level_3/build_system/storage/Storage_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var peti := scene.instantiate() as Node2D
	peti.set_meta("server_spawned", true)
	induk.add_child(peti)
	peti.global_position = pos
	JADUAL.guna_putaran(peti, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	peti.set_meta("hp_serangan", hp_val)
	var hpmax := maxi(hp_val, 2)
	peti.set_meta("hp_sasaran_maks", hpmax)
	if peti.has_method("pakai_keadaan_storan"):
		peti.call("pakai_keadaan_storan", data.get("simpanan", []))
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var storage_script = load("res://scene/level_3/build_system/storage/storage_actual.gd")
	if bahan_script != null and storage_script != null and storage_script.has_method("kos_bina_data"):
		var kos := []
		for d in storage_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), peti, -1)

func _main_kesan_storage_state(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for s in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			if s.has_method("pakai_keadaan_storan"):
				s.call("pakai_keadaan_storan", data.get("simpanan", []))
			return

func _main_kesan_storage_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_storage_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var storage_script = load("res://scene/level_3/build_system/storage/storage_actual.gd")
			if bahan_script != null and storage_script != null and storage_script.has_method("kos_bina_data"):
				var kos := []
				for d in storage_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_charging_station_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Buang plan charger yang sepadan, jika ada.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("ChargingStation"):
				r.queue_free()
	# Elak duplikasi (termasuk nod yang sedang queue_free).
	for s in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var charger := scene.instantiate() as Node2D
	charger.set_meta("server_spawned", true)
	induk.add_child(charger)
	charger.global_position = pos
	JADUAL.guna_putaran(charger, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	charger.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	charger.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var charger_script = load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.gd")
	if bahan_script != null and charger_script != null and charger_script.has_method("kos_bina_data"):
		var kos := []
		for d in charger_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), charger, -1)

func _main_kesan_fabricator_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Buang plan fabricator yang sepadan, jika ada.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Fabricator"):
				r.queue_free()
	# Elak duplikasi (termasuk nod yang sedang queue_free).
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Fabricator":
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var fab := scene.instantiate() as Node2D
	fab.set_meta("server_spawned", true)
	induk.add_child(fab)
	fab.global_position = pos
	JADUAL.guna_putaran(fab, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	fab.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	fab.set_meta("hp_sasaran_maks", hpmax)
	var craft = data.get("craft", {})
	if not (typeof(craft) == TYPE_DICTIONARY) or craft.is_empty():
		craft = {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": [], "has_power": true}
	if fab.has_method("_pakai_keadaan"):
		fab.call("_pakai_keadaan", craft)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var fab_script = load("res://scene/level_3/build_system/fabricator/fabricator_actual.gd")
	if bahan_script != null and fab_script != null and fab_script.has_method("kos_bina_data"):
		var kos := []
		for d in fab_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), fab, -1)

func _main_kesan_solar_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("SolarModule"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_solar(s)
		# Lepaskan pemilikan pada inverter (elak ghost owner).
		if "inverter_pembeli" in s:
			s.inverter_pembeli = null
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var solar_script = load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.gd")
			if bahan_script != null and solar_script != null and solar_script.has_method("kos_bina_data"):
				var kos := []
				for d in solar_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0 and (str(data.get("email", "")) == "" or NetworkManager.email == str(data.get("email", ""))):
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_solar_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for s in get_tree().get_nodes_in_group("SolarModule"):
		if not is_instance_valid(s) or not (s is Node2D):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_baru := int(data.get("hp", 2))
		var hp_lama := int(s.get_meta("hp_serangan", hp_baru))
		s.set_meta("hp_serangan", hp_baru)
		if hp_baru > hp_lama:
			_bunyi_baiki_siap(pos)
		var bhp = load("res://scene/level_3/build_system/BarHP.gd")
		if bhp != null:
			bhp.buang(s)
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if ret != null:
			ret.buang(s)
		return

func _main_kesan_solar_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Buang plan solar jika ada.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		var laluan_r := _laluan_rancangan(r)
		if laluan_r.contains("SolarModule") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()
	# Elak duplikasi (termasuk nod yang sedang menunggu queue_free).
	for s in get_tree().get_nodes_in_group("SolarModule"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var solar := scene.instantiate() as Node2D
	induk.add_child(solar)
	solar.global_position = pos
	JADUAL.guna_putaran(solar, int(data.get("rotasi", data.get("rot", 0))))
	solar.set_meta("server_spawned", true)
	var hp_val := int(data.get("hp", 2))
	solar.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	solar.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var solar_script = load("res://scene/level_3/build_system/SolarModule/SolarModuleActual.gd")
	if bahan_script != null and solar_script != null and solar_script.has_method("kos_bina_data"):
		var kos := []
		for d in solar_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), solar, -1)

func _main_kesan_inverter_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_inverter_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for inv in get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(inv) or not (inv is Node2D):
			continue
		if (inv as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_baru := int(data.get("hp", 5))
		var hp_lama := int(inv.get_meta("hp_serangan", hp_baru))
		inv.set_meta("hp_serangan", hp_baru)
		if hp_baru > hp_lama:
			_bunyi_baiki_siap(pos)
		var bhp = load("res://scene/level_3/build_system/BarHP.gd")
		if bhp != null:
			bhp.buang(inv)
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if ret != null:
			ret.buang(inv)
		return

func _main_kesan_inverter_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for inv in get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(inv) or not (inv is Node2D):
			continue
		if (inv as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_inverter(inv)
		# Popup +1 bahan jika tidak rosak (sama seperti singleplayer).
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			if bahan_script != null:
				var kos := []
				var inv_script = load("res://scene/level_3/build_system/PowerInverter/PowerInverterActual.gd")
				if inv_script != null and inv_script.has_method("kos_bina_data"):
					for d in inv_script.kos_bina_data():
						var ikon = null
						var ipath := str(d.get("ikon_path", ""))
						if ipath != "":
							ikon = load(ipath)
						kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), inv, 1)
		inv.queue_free()
		return

## ---- Turret (server-authoritative) --------------------------------------
func _main_kesan_turret_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("Turret"):
				return
	var preview_scene := load("res://scene/level_3/build_system/turret/TurretPreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_turret_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if _laluan_rancangan(r).contains("Turret") and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_turret_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("Turret"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/turret/TurretActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var turret := scene.instantiate() as Node2D
	turret.set_meta("server_spawned", true)
	induk.add_child(turret)
	turret.global_position = pos
	JADUAL.guna_putaran(turret, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 15))
	if hp_val < 1:
		hp_val = 15
	var hp_maks := int(data.get("hp_maks", 15))
	if hp_maks < hp_val:
		hp_maks = hp_val
	turret.set_meta("hp_serangan", hp_val)
	turret.set_meta("hp_sasaran_maks", hp_maks)
	if data.has("rot") and turret.get("sprite") is Node2D:
		(turret.get("sprite") as Node2D).global_rotation = float(data.get("rot", 0.0))
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	if bahan_script != null and turret.has_method("kos_bina"):
		var kos := []
		for d in turret.call("kos_bina"):
			kos.append({
				"id": str(d.get("id", "")),
				"nama": str(d.get("nama", "")),
				"ikon": d.get("ikon", null),
				"diperlukan": int(d.get("diperlukan", 0)),
			})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), turret, -1)
	if hp_val < hp_maks:
		_main_kesan_turret_hp({"x": pos.x, "y": pos.y, "hp": hp_val, "hp_maks": hp_maks})

func _main_kesan_turret_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 15))
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		var hpmax := int(data.get("hp_maks", s.get_meta("hp_sasaran_maks", 15)))
		if hpmax < 1:
			hpmax = 15
		s.set_meta("hp_sasaran_maks", hpmax)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		if s.has_method("_segarkan_repair"):
			s.call("_segarkan_repair")
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_turret_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			if bahan_script != null and s.has_method("kos_bina"):
				var kos := []
				for d in s.call("kos_bina"):
					kos.append({
						"id": str(d.get("id", "")),
						"nama": str(d.get("nama", "")),
						"ikon": d.get("ikon", null),
						"diperlukan": int(d.get("diperlukan", 0)),
					})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _cari_turret_pada(pos: Vector2) -> Node:
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return s
	return null

func _terapkan_keadaan_turret(st: Dictionary) -> void:
	var pos := Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
	var node := _cari_turret_pada(pos)
	if node != null and node.has_method("_pakai_keadaan_server"):
		node.call("_pakai_keadaan_server", float(st.get("rot", 0.0)), bool(st.get("power", false)), bool(st.get("sasaran", false)))

func _proses_turret_state_tertunda() -> void:
	if _turret_state_tertunda.is_empty():
		return
	for k in _turret_state_tertunda.keys():
		var st = _turret_state_tertunda[k]
		if typeof(st) != TYPE_DICTIONARY:
			_turret_state_tertunda.erase(k)
			continue
		var pos := Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
		if not _boleh_papar_jauh("turret|" + str(k), pos):
			continue
		_turret_state_tertunda.erase(k)
		_terapkan_keadaan_turret(st)
		_catat_item(true, not _objek_dekat(pos))

func _main_kesan_turret_state(data: Dictionary) -> void:
	var senarai = data.get("senarai", [])
	if not (senarai is Array):
		return
	var peta: Dictionary = {}
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		peta[_kunci_pos((s as Node2D).global_position)] = s
	for st in senarai:
		if typeof(st) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
		var k := _kunci_pos(pos)
		var sig := "%.3f|%s|%s" % [float(st.get("rot", 0.0)), str(bool(st.get("power", false))), str(bool(st.get("sasaran", false)))]
		if str(_turret_state_sig.get(k, "")) == sig:
			_catat_item(false, not _objek_dekat(pos), true)
			continue
		var dekat := _objek_dekat(pos)
		if not dekat and not _boleh_papar_jauh("turret|" + k, pos):
			_turret_state_sig[k] = sig
			_turret_state_tertunda[k] = st
			_catat_item(false, true, false)
			continue
		var node = peta.get(k, null)
		if node != null and node.has_method("_pakai_keadaan_server"):
			node.call("_pakai_keadaan_server", float(st.get("rot", 0.0)), bool(st.get("power", false)), bool(st.get("sasaran", false)))
			_turret_state_sig[k] = sig
			_catat_item(true, not dekat)
		else:
			_catat_item(false, not dekat, true)

func _main_kesan_turret_shot(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	if pid <= 0:
		return
	if _peluru_turret.has(pid):
		return
	var peluru := TURRET_BULLET_SCENE.instantiate() as Node2D
	if peluru == null:
		return
	peluru.set_physics_process(false)
	peluru.set_process(false)
	if peluru is Area2D:
		(peluru as Area2D).monitoring = false
		(peluru as Area2D).monitorable = false
		(peluru as Area2D).collision_layer = 0
		(peluru as Area2D).collision_mask = 0
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	peluru.set_meta(LapisanRef.META_ID_LAPISAN, LapisanRef.ID_LUAR)
	peluru.global_rotation = float(data.get("rot", 0.0))
	get_tree().current_scene.add_child(peluru)
	peluru.global_position = pos
	_peluru_turret[pid] = peluru
	var tx := float(data.get("tx", pos.x))
	var ty := float(data.get("ty", pos.y))
	for s in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(s) or not (s is Node2D):
			continue
		if (s as Node2D).global_position.distance_to(Vector2(tx, ty)) <= 8.0:
			if s.has_method("_kesan_tembakan"):
				s.call("_kesan_tembakan")
			break

func _main_kesan_turret_peluru(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	var peluru = _peluru_turret.get(pid)
	if peluru == null or not is_instance_valid(peluru):
		return
	var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	(peluru as Node2D).global_position = pos_baru
	if data.has("rot"):
		(peluru as Node2D).global_rotation = float(data.get("rot", 0.0))

func _main_kesan_turret_hit(data: Dictionary) -> void:
	_buang_peluru_turret(int(data.get("pid", 0)))
	var id := int(data.get("musuh", 0))
	if id <= 0:
		return
	var mob = _musuh.get(str(id))
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if mob != null and is_instance_valid(mob):
		pos = (mob as Node2D).global_position
		_kemas_kini_musuh(mob, int(data.get("hp", 0)))
		if _musuh_sasaran.has(str(id)):
			_musuh_sasaran[str(id)]["hp"] = int(data.get("hp", 0))
		DamageNumber.tunjuk(mob, pos, float(data.get("damage", 0.0)))
		var hp_maks := int(data.get("max_hp", 0))
		if hp_maks > 0:
			DamageNumber.tunjuk_hp(mob, int(data.get("hp", 0)), hp_maks)

func _main_kesan_turret_luput(data: Dictionary) -> void:
	_buang_peluru_turret(int(data.get("pid", 0)))

func _buang_peluru_turret(pid: int) -> void:
	if pid <= 0:
		return
	var peluru = _peluru_turret.get(pid)
	if peluru != null and is_instance_valid(peluru):
		peluru.queue_free()
	_peluru_turret.erase(pid)

## Tembakan dron server (drone_shot): cipta peluru visual untuk semua klien.
## Posisi peluru kemudian dikemas kini oleh server melalui drone_peluru.
func _main_kesan_drone_shot(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	if pid <= 0:
		return
	if _peluru_dron.has(pid):
		return
	var index := clampi(int(data.get("index", 0)), 0, DRONE_BULLET_SCENES.size() - 1)
	var scene: PackedScene = DRONE_BULLET_SCENES[index]
	if scene == null:
		return
	var peluru := scene.instantiate() as Node2D
	if peluru == null:
		return
	# Visual sahaja: server yang tentukan posisi, hit dan damage.
	peluru.set_physics_process(false)
	peluru.set_process(false)
	if peluru is Area2D:
		(peluru as Area2D).monitoring = false
		(peluru as Area2D).monitorable = false
		(peluru as Area2D).collision_layer = 0
		(peluru as Area2D).collision_mask = 0
	var pos := Vector2(float(data.get("dx", 0.0)), float(data.get("dy", 0.0)))
	var sasaran := Vector2(float(data.get("mx", pos.x)), float(data.get("my", pos.y)))
	var arah := sasaran - pos
	if arah.length() > 0.001:
		peluru.global_rotation = arah.angle()
	peluru.set_meta(LapisanRef.META_ID_LAPISAN, _id_lapisan_pemain_mp(str(data.get("owner", ""))))
	get_tree().current_scene.add_child(peluru)
	peluru.global_position = pos
	_peluru_dron[pid] = peluru
	# Bunyi tembakan dron pemain lain; pemilik sudah mainkan bunyi tempatan.
	if str(data.get("owner", "")) != str(NetworkManager.user_id):
		Sfx.mainkan_di("tembakan", pos, -7.0)

## Tembakan auto Gun server (gun_shot): peluru visual DroneBullet untuk semua
## klien; pemilik tempatan sudah mainkan bunyi dan ikon reload sendiri.
func _main_kesan_gun_shot(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	if pid <= 0:
		return
	if not _peluru_dron.has(pid):
		var peluru: Node2D = null
		if GUN_BULLET_SCENE != null:
			peluru = GUN_BULLET_SCENE.instantiate() as Node2D
		if peluru != null:
			# Visual sahaja: server tentukan posisi, hit dan damage HP mob.
			peluru.set_physics_process(false)
			peluru.set_process(false)
			if peluru is Area2D:
				(peluru as Area2D).monitoring = false
				(peluru as Area2D).monitorable = false
				(peluru as Area2D).collision_layer = 0
				(peluru as Area2D).collision_mask = 0
			var pos := Vector2(float(data.get("dx", 0.0)), float(data.get("dy", 0.0)))
			var sasaran := Vector2(float(data.get("mx", pos.x)), float(data.get("my", pos.y)))
			var arah := sasaran - pos
			if arah.length() > 0.001:
				peluru.global_rotation = arah.angle()
			peluru.set_meta(LapisanRef.META_ID_LAPISAN, _id_lapisan_pemain_mp(str(data.get("owner", ""))))
			var bekas: Node = get_tree().current_scene
			if bekas == null:
				bekas = get_parent()
			if bekas != null:
				bekas.add_child(peluru)
				peluru.global_position = pos
				_peluru_dron[pid] = peluru
	var pos_tembak := Vector2(float(data.get("dx", 0.0)), float(data.get("dy", 0.0)))
	var owner_id := str(data.get("owner", ""))
	if owner_id != str(NetworkManager.user_id):
		Sfx.mainkan_di("tembakan", pos_tembak, -7.0)
		# Semua klien nampak pistol tersembunyi dan ikon reload pada tangan yang
		# betul: 3 s satu pistol, kanan kemudian kiri (6 s) untuk dua pistol.
		if bool(data.get("reload", false)):
			var pemain_jauh = _pemain_jauh.get(owner_id)
			if pemain_jauh != null and is_instance_valid(pemain_jauh) and pemain_jauh is Node2D:
				var senarai_tangan = data.get("reload_tangan", [])
				if typeof(senarai_tangan) != TYPE_ARRAY or (senarai_tangan as Array).is_empty():
					senarai_tangan = ["right_hand"]
				PistolVisualRef.mula_reload_remote(pemain_jauh as Node2D, senarai_tangan as Array)

func _main_kesan_drone_peluru(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	var peluru = _peluru_dron.get(pid)
	if peluru == null or not is_instance_valid(peluru):
		return
	var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var arah: Vector2 = pos_baru - (peluru as Node2D).global_position
	if arah.length() > 0.001:
		(peluru as Node2D).global_rotation = arah.angle()
	(peluru as Node2D).global_position = pos_baru

func _main_kesan_drone_hit(data: Dictionary) -> void:
	_buang_peluru_dron(int(data.get("pid", 0)))
	var id := str(int(data.get("musuh", 0)))
	var mob = _musuh.get(id)
	var pos := Vector2(float(data.get("x", data.get("mx", 0.0))), float(data.get("y", data.get("my", 0.0))))
	var hp := int(data.get("hp", 0))
	var hp_maks := int(data.get("max_hp", 0))
	if mob != null and is_instance_valid(mob):
		pos = (mob as Node2D).global_position
		_kemas_kini_musuh(mob, hp)
		if _musuh_sasaran.has(id):
			_musuh_sasaran[id]["hp"] = hp
		DamageNumber.tunjuk(mob, pos, float(data.get("damage", 0.0)))
		if hp_maks > 0:
			DamageNumber.tunjuk_hp(mob, hp, hp_maks)

func _main_kesan_drone_luput(data: Dictionary) -> void:
	_buang_peluru_dron(int(data.get("pid", 0)))

func _buang_peluru_dron(pid: int) -> void:
	if pid <= 0:
		return
	var peluru = _peluru_dron.get(pid)
	if peluru != null and is_instance_valid(peluru):
		peluru.queue_free()
	_peluru_dron.erase(pid)

## Nombor damage gerudi Mining Ship pada mob (sama singleplayer): satu nombor
## di posisi setiap mob yang terkena AOE dengan nilai damage yang dikira
## server, dan bar HP dikemas kini ikut hp/max_hp server.
func _main_kesan_kapal_lombong_mob(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var id := str(int(data.get("musuh", 0)))
	var mob = _musuh.get(id)
	var hp := int(data.get("hp", 0))
	var hp_maks := int(data.get("max_hp", 0))
	var sah := mob != null and is_instance_valid(mob)
	if sah:
		pos = (mob as Node2D).global_position
		_kemas_kini_musuh(mob, hp)
		if _musuh_sasaran.has(id):
			_musuh_sasaran[id]["hp"] = hp
	DamageNumber.tunjuk(mob if sah else self, pos, float(data.get("damage", 0.0)))
	if sah and hp_maks > 0:
		# Tunjuk 0 supaya klien nampak HP habis sebelum mob mati.
		DamageNumber.tunjuk_hp(mob, hp, hp_maks)

## ---- Tembakan rail gun kapal daripada server -----------------------------
func _main_kesan_ship_shot(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	if pid <= 0 or _peluru_ship.has(pid):
		return
	var peluru := SHIP_BULLET_SCENE.instantiate() as Node2D
	if peluru == null:
		return
	# Visual sahaja: server yang tentukan posisi, hit dan damage.
	peluru.set_physics_process(false)
	peluru.set_process(false)
	if peluru is Area2D:
		(peluru as Area2D).monitoring = false
		(peluru as Area2D).monitorable = false
		(peluru as Area2D).collision_layer = 0
		(peluru as Area2D).collision_mask = 0
	var pos := Vector2(float(data.get("dx", 0.0)), float(data.get("dy", 0.0)))
	var sasaran := Vector2(float(data.get("mx", pos.x)), float(data.get("my", pos.y)))
	var arah := sasaran - pos
	var sudut := arah.angle() if arah.length() > 0.001 else 0.0
	# Utamakan sudut muncung daripada server (tetap sepanjang peluru terbang).
	if data.has("rot"):
		sudut = float(data.get("rot", 0.0))
	peluru.global_rotation = sudut + PI * 0.5
	get_tree().current_scene.add_child(peluru)
	# Matikan simulasi tempatan SELEPAS masuk pokok. set_physics_process(false)
	# sebelum add_child tidak kekal di Godot 4, jadi peluru bergerak sendiri
	# (600 px/s) dan juga diheret oleh paket ship_peluru server -> nampak
	# seperti peluru ghost/pendua. Kini satu peluru hanya ikut posisi server.
	peluru.set_physics_process(false)
	peluru.set_process(false)
	peluru.global_position = pos
	_peluru_ship[pid] = peluru
	# Kilat muncung pada menara kapal yang menembak (semua jenis kapal yang
	# ada menara; kapal lombong tiada menara jadi tiada kilat).
	var kapal_terdekat: Node2D = null
	var jarak_kapal := 48.0
	for kapal in _kapal_server.values():
		if kapal == null or not is_instance_valid(kapal) or not (kapal is Node2D):
			continue
		var j: float = (kapal as Node2D).global_position.distance_to(pos)
		if j <= jarak_kapal:
			jarak_kapal = j
			kapal_terdekat = kapal
	if kapal_terdekat != null and kapal_terdekat.has_method("kilat_menara_di"):
		kapal_terdekat.call("kilat_menara_di", pos)

func _main_kesan_ship_peluru(data: Dictionary) -> void:
	var pid := int(data.get("pid", 0))
	var peluru = _peluru_ship.get(pid)
	if peluru == null or not is_instance_valid(peluru):
		return
	var pos_baru := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Putaran ikut arah muncung yang dihantar server, sama untuk semua klien.
	# Jangan kira semula dari beza posisi (itu boleh buat peluru nampak pusing
	# bila paket lambat atau sasaran bergerak).
	if data.has("rot"):
		(peluru as Node2D).global_rotation = float(data.get("rot", 0.0)) + PI * 0.5
	else:
		var arah: Vector2 = pos_baru - (peluru as Node2D).global_position
		if arah.length() > 0.001:
			(peluru as Node2D).global_rotation = arah.angle() + PI * 0.5
	(peluru as Node2D).global_position = pos_baru

func _main_kesan_ship_hit(data: Dictionary) -> void:
	_buang_peluru_ship(int(data.get("pid", 0)))
	var id := str(int(data.get("musuh", 0)))
	var mob = _musuh.get(id)
	var pos := Vector2(float(data.get("x", data.get("mx", 0.0))), float(data.get("y", data.get("my", 0.0))))
	var hp := int(data.get("hp", 0))
	var hp_maks := int(data.get("max_hp", 0))
	if mob != null and is_instance_valid(mob):
		pos = (mob as Node2D).global_position
		_kemas_kini_musuh(mob, hp)
		if _musuh_sasaran.has(id):
			_musuh_sasaran[id]["hp"] = hp
		DamageNumber.tunjuk(mob, pos, float(data.get("damage", 0.0)))
		if hp_maks > 0:
			DamageNumber.tunjuk_hp(mob, hp, hp_maks)

func _main_kesan_ship_luput(data: Dictionary) -> void:
	_buang_peluru_ship(int(data.get("pid", 0)))

func _buang_peluru_ship(pid: int) -> void:
	if pid <= 0:
		return
	var peluru = _peluru_ship.get(pid)
	if peluru != null and is_instance_valid(peluru):
		peluru.queue_free()
	_peluru_ship.erase(pid)

## ---- Sarang lebah (state + sentuhan harvest) -----------------------------
func _kemas_kini_sarang_server(senarai: Array) -> void:
	var dipakai := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0":
			continue
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var sarang: Node2D = null
		var jarak_terbaik := 4.0
		for nod in get_tree().get_nodes_in_group("SarangLebah"):
			if not (nod is Node2D) or not is_instance_valid(nod) or dipakai.has(nod):
				continue
			if bool(nod.get_meta("dari_server", false)):
				continue
			var j: float = (nod as Node2D).global_position.distance_to(pos)
			if j <= jarak_terbaik:
				jarak_terbaik = j
				sarang = nod as Node2D
		if sarang == null:
			continue
		dipakai[sarang] = true
		sarang.set_meta("id_server", id)
		if sarang.has_method("pakai_state_server"):
			sarang.call("pakai_state_server", item)
		_sarang_server[id] = sarang

## Bekas cermin konsol server: guna Container spawner TheAquaHusk supaya
## konsol mewarisi kawasan gelap/cahaya. Fallback Node2D di bawah level.
func _dapat_bekas_konsol() -> Node2D:
	if _bekas_konsol != null and is_instance_valid(_bekas_konsol):
		return _bekas_konsol
	for sp in get_tree().get_nodes_in_group("BrokenWallConsoleSpawner"):
		if sp == null or not is_instance_valid(sp):
			continue
		var c = sp.get_node_or_null("Container")
		if c is Node2D:
			_bekas_konsol = c as Node2D
			return _bekas_konsol
	var nod := Node2D.new()
	nod.name = "KonsolServer"
	get_parent().add_child(nod)
	_bekas_konsol = nod
	return nod

func _spawn_konsol_server(id_konsol: int, pos: Vector2, rot: float, baki: int, lapisan: int = 1) -> void:
	if _konsol_server.has(id_konsol) and is_instance_valid(_konsol_server[id_konsol]):
		return
	var konsol := KONSOL_SCENE.instantiate() as Node2D
	if konsol == null:
		return
	konsol.name = "KonsolServer_%d" % id_konsol
	konsol.set_meta("dari_server", true)
	konsol.set_meta("id_server", str(id_konsol))
	if konsol.get("id_konsol") != null:
		konsol.set("id_konsol", id_konsol)
	if "id_lapisan_kawasan" in konsol:
		konsol.set("id_lapisan_kawasan", maxi(0, lapisan))
	else:
		konsol.set_meta(LapisanRef.META_ID_LAPISAN, maxi(0, lapisan))
	if konsol.has_method("pakai_baki_server"):
		konsol.call("pakai_baki_server", baki)
	_dapat_bekas_konsol().add_child(konsol)
	konsol.global_position = pos
	konsol.global_rotation = rot
	if konsol.has_method("_kemas_kini_cahaya"):
		konsol.call("_kemas_kini_cahaya")
	_konsol_server[id_konsol] = konsol

func _buang_konsol_server(id_konsol: int) -> void:
	var konsol = _konsol_server.get(id_konsol, null)
	if konsol != null and is_instance_valid(konsol):
		konsol.queue_free()
	_konsol_server.erase(id_konsol)
	_sentuh_konsol.erase(id_konsol)

## Klien ikut state konsol server: spawn/buang dan baki ketukan ikut snapshot.
func _kemas_kini_konsol_server(senarai: Array) -> void:
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id_konsol := int(item.get("id", 0))
		if id_konsol <= 0 or wujud.has(id_konsol):
			continue
		wujud[id_konsol] = true
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var baki := int(item.get("baki", 5))
		var lapisan := int(item.get("lapisan", LapisanRef.ID_AQUA))
		var lama = _konsol_server.get(id_konsol, null)
		if lama == null or not is_instance_valid(lama) or lama.is_queued_for_deletion():
			_spawn_konsol_server(id_konsol, pos, rot, baki, lapisan)
		else:
			if lama is Node2D:
				(lama as Node2D).global_position = pos
				(lama as Node2D).global_rotation = rot
			if "id_lapisan_kawasan" in lama:
				lama.set("id_lapisan_kawasan", maxi(0, lapisan))
			if lama.has_method("pakai_baki_server"):
				if lama.get("baki_ketukan") == null or int(lama.get("baki_ketukan")) != baki:
					lama.call("pakai_baki_server", baki)
	for id_k in _konsol_server.keys().duplicate():
		if not wujud.has(int(id_k)):
			_buang_konsol_server(int(id_k))

## Nod BrokenWallConsole tempatan ikut id_konsol (0 = mana-mana).
func _konsol_tempatan(id_konsol: int = 0) -> Node2D:
	for nod in get_tree().get_nodes_in_group("BrokenWallConsole"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if id_konsol <= 0 or int(nod.get("id_konsol")) == id_konsol:
			return nod as Node2D
	return null

## Hantar permintaan ketukan konsol dinding bila pemain tempatan menyentuh
## konsol dengan sekurang-kurangnya satu tangan kosong. Macam meteor: ketukan
## pertama serta-merta, kemudian setiap sela_harvest (1 saat) sehingga baki
## ketukan habis; server yang sahkan & beri drop (maks 5 item).
func _kemas_kini_harvest_konsol() -> void:
	if not NetworkManager.aktif or not NetworkManager.is_ready:
		return
	var pemain := _pemain_tempatan()
	if pemain == null or _dalam_kapal(pemain):
		_sentuh_konsol.clear()
		return
	var vital: Dictionary = NetworkManager.vital_tersimpan
	if bool(vital.get("mati", false)):
		_sentuh_konsol.clear()
		return
	var tangan_kosong: bool = EquipSenjataRef.tangan_kosong(pemain)
	var sekarang := Time.get_ticks_msec() / 1000.0
	for konsol in get_tree().get_nodes_in_group("BrokenWallConsole"):
		if not (konsol is Node2D) or not is_instance_valid(konsol) or konsol.is_queued_for_deletion():
			continue
		var id := int(konsol.get("id_konsol"))
		if konsol.get("baki_ketukan") != null and int(konsol.get("baki_ketukan")) <= 0:
			_sentuh_konsol.erase(id)
			continue
		if konsol.has_method("lapisan_sama_dengan") \
				and not bool(konsol.call("lapisan_sama_dengan", pemain)):
			_sentuh_konsol.erase(id)
			continue
		if not konsol.has_method("dalam_jidar_harvest") \
				or not bool(konsol.call("dalam_jidar_harvest", pemain.global_position)):
			_sentuh_konsol.erase(id)
			continue
		if SuluhanRef.konsol_disekat_gelap(pemain, (konsol as Node2D).global_position):
			SuluhanRef.tunjuk_tolak(pemain, "harvest", (konsol as Node2D).global_position)
			_sentuh_konsol.erase(id)
			continue
		if not tangan_kosong:
			SuluhanRef.tunjuk_tolak(pemain, "tangan", (konsol as Node2D).global_position)
			_sentuh_konsol.erase(id)
			continue
		var sela := 1.0
		if konsol.get("sela_harvest") != null:
			sela = maxf(float(konsol.get("sela_harvest")), 0.1)
		var bila := float(_sentuh_konsol.get(id, -1.0))
		if bila < 0.0:
			_sentuh_konsol[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "konsol_harvest", "id": id})
		elif sekarang >= bila:
			_sentuh_konsol[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "konsol_harvest", "id": id})

## Kesan satu ketukan BrokenWallConsole daripada server: semua klien main
## animasi dan SFX scrap; pengharvest tempatan dapat chime `dapat_item` sekali
## dan baki ketukan tempatan dikemas kini ikut nilai server.
func _main_kesan_konsol_harvest(data: Dictionary) -> void:
	var id := int(data.get("id", 0))
	var konsol := _konsol_tempatan(id)
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var tempatan: bool = str(int(data.get("oleh", 0))) == str(NetworkManager.user_id)
	if konsol != null and konsol.has_method("pakai_baki_server") and data.has("baki"):
		konsol.call("pakai_baki_server", int(data.get("baki", -1)))
	if konsol != null and konsol.has_method("kesan_harvest_server"):
		konsol.call("kesan_harvest_server", tempatan)
	else:
		Sfx.mainkan_di("retak", pos, -4.0)
		if tempatan:
			Sfx.mainkan_di("dapat_item", pos, -4.0)
	if tempatan:
		if konsol != null and konsol.get("baki_ketukan") != null and int(konsol.get("baki_ketukan")) <= 0:
			_sentuh_konsol.erase(id)
		else:
			var sela := maxf(float(data.get("sela_harvest", 1.0)), 0.1)
			_sentuh_konsol[id] = Time.get_ticks_msec() / 1000.0 + sela + 0.05

func _main_kesan_sarang_harvest(data: Dictionary) -> void:
	var id := str(int(data.get("id", 0)))
	if id == "0":
		return
	var sarang = _sarang_server.get(id)
	if sarang == null or not is_instance_valid(sarang):
		return
	if sarang.has_method("pakai_state_server"):
		sarang.call("pakai_state_server", data)
	if sarang.has_method("kesan_denyut_server"):
		sarang.call("kesan_denyut_server")
	if bool(data.get("habis_baru", false)) and sarang.has_method("kesan_habis_server"):
		sarang.call("kesan_habis_server")
	if str(int(data.get("oleh", 0))) == str(NetworkManager.user_id):
		var sela := maxf(float(data.get("sela_harvest", 1.0)), 0.1)
		_sentuh_sarang[id] = Time.get_ticks_msec() / 1000.0 + sela + 0.05

func _jarak_harvest_sarang(sarang: Node) -> float:
	var bentuk := sarang.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		return (bentuk.shape as CircleShape2D).radius + 6.0
	return 50.0

func _kemas_kini_harvest_sarang() -> void:
	if not NetworkManager.aktif or not NetworkManager.is_ready:
		return
	var pemain := _pemain_tempatan()
	if pemain == null or _dalam_kapal(pemain):
		return
	var vital: Dictionary = NetworkManager.vital_tersimpan
	if bool(vital.get("mati", false)):
		return
	if not EquipSenjataRef.boleh_aksi_tangan(pemain, "harvest"):
		_sentuh_sarang.clear()
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	for id in _sarang_server.keys():
		var sarang = _sarang_server[id]
		if sarang == null or not is_instance_valid(sarang) or sarang.is_queued_for_deletion():
			continue
		var jarak: float = pemain.global_position.distance_to((sarang as Node2D).global_position)
		if jarak > _jarak_harvest_sarang(sarang):
			_sentuh_sarang.erase(id)
			continue
		if bool(sarang.get("habis")):
			_sentuh_sarang.erase(id)
			continue
		if SuluhanRef.aksi_disekat_gelap(pemain, (sarang as Node2D).global_position, sarang as Node):
			SuluhanRef.tunjuk_tolak(pemain, "harvest", (sarang as Node2D).global_position)
			_sentuh_sarang.erase(id)
			continue
		var sela := 1.0
		if sarang.get("sela_harvest") != null:
			sela = maxf(float(sarang.get("sela_harvest")), 0.1)
		var guna_alat: bool = EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") != ""
		sela = EquipSenjataRef.sela_aksi(sela, guna_alat)
		var bila := float(_sentuh_sarang.get(id, -1.0))
		if bila < 0.0:
			_sentuh_sarang[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "sarang_harvest", "id": int(id)})
		elif sekarang >= bila:
			_sentuh_sarang[id] = sekarang + sela + 0.05
			NetworkManager.send({"type": "sarang_harvest", "id": int(id)})

## Animasi teleport naik/keluar kapal untuk pemain lain: kesan gate di kedua-dua
## hujung, bunyi teleport, dan badan pemain jauh dilindung/keluar ikut arah.
func _on_kesan_kapal_scrap(data: Dictionary) -> void:
	var kid := str(int(data.get("kapal", 0)))
	var kapal = _kapal_server.get(kid)
	if kapal == null or not is_instance_valid(kapal):
		return
	if kapal.has_method("mula_animasi_scrap_server"):
		kapal.call("mula_animasi_scrap_server")

## Kapal selesai discrap di server: buang nod serta-merta dari semua klien.
## Snapshot seterusnya juga tiada kapal ini; id diingati supaya snapshot lewat
## tidak menghidupkannya semula.
func _main_kesan_kapal_hapus(data: Dictionary) -> void:
	var kid := str(int(data.get("kapal", data.get("id", 0))))
	if kid == "0" or kid == "":
		return
	_kapal_hapus_id[kid] = true
	_katup_kapal_dipadam(kid)

## Popup "+N <nama>" hasil scrap untuk pemain yang menekan Scrap. Inventori
## sudah dikemas kini oleh mesej "inventori" server; di sini papar iklan sahaja
## (jangan tambah item lagi). Susunan dan saiz sama seperti singleplayer.
func _on_kesan_kapal_scrap_siap(data: Dictionary) -> void:
	var senarai = data.get("items", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	var pos_dunia := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0))) + Vector2(0.0, -10.0)
	var ofset := 0.0
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var banyak := int(item.get("jumlah", 0))
		if banyak <= 0:
			continue
		var ikon_tex: Texture2D = SkripNetwork.ikon_item(item)
		DropComponent.tunjuk_popup_bahan(
			ikon_tex, banyak, str(item.get("nama", "Item")),
			pos_dunia + Vector2(0.0, ofset), self
		)
		ofset -= 9.0

func _on_kesan_kapal(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	if id == "" or id == NetworkManager.user_id:
		return
	var naik := str(data.get("kesan", "")) == "kapal_naik"
	var pos_lama := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var pos_baru := Vector2(float(data.get("nx", 0.0)), float(data.get("ny", 0.0)))
	_main_kesan_gate(pos_lama, false)
	Sfx.mainkan_di("teleport", pos_lama, -5.0)
	_main_kesan_gate(pos_baru, true)
	Sfx.mainkan_di("teleport", pos_baru, -10.0, 1.08)
	_dalam_kapal_jauh[id] = naik
	var nod = _pemain_jauh.get(id)
	if nod == null or not is_instance_valid(nod):
		return
	_posisi_sasaran[id] = pos_baru
	_pos_terakhir_jauh[id] = pos_baru
	nod.global_position = pos_baru
	if naik:
		# Pemain masuk kapal: badan hilang, hanya kesan teleport kelihatan.
		_pulihkan_alpha_penuh_jauh(nod)
		nod.visible = false
	else:
		# Pemain keluar kapal: badan muncul semula di luar kapal dan berkilau.
		nod.visible = true
		nod.scale = Vector2.ONE
		_pulihkan_alpha_penuh_jauh(nod)
		_kelip_badan_jauh(nod)

## Kesan server tukar lapisan kawasan (tangga turun/naik, pintu bawah).
## Klien ikut sahaja: tembah tempatan main animasi bila aksi tangga, pemain
## jauh terus ikut ID lapisan baharu dari kesan/snapshot.
func _main_kesan_lapisan_kawasan(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	var id_lapisan := int(data.get("id_lapisan", 0))
	var aksi := str(data.get("aksi", ""))
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if id == str(NetworkManager.user_id):
		var pemain := _pemain_tempatan()
		if pemain == null or not is_instance_valid(pemain):
			return
		if aksi == "turun" or aksi == "naik":
			var grup := "TanggaTurunAqua" if aksi == "turun" else "TanggaNaikAqua"
			var tangga: Node = null
			for n in get_tree().get_nodes_in_group(grup):
				if n != null and is_instance_valid(n) and n.has_method("mainkan_transisi_server"):
					tangga = n
					break
			if tangga != null:
				tangga.call("mainkan_transisi_server", pemain, id_lapisan, pos)
				return
		if pemain.has_method("tetapkan_id_lapisan_kawasan"):
			pemain.call("tetapkan_id_lapisan_kawasan", id_lapisan)
		if aksi == "turun" or aksi == "naik":
			pemain.global_position = pos
	else:
		var nod = _pemain_jauh.get(id)
		if nod != null and is_instance_valid(nod) and nod is Node2D:
			var nod2d := nod as Node2D
			_lapisan_jauh[id] = id_lapisan
			_pakai_lapisan_pemain_jauh(nod, id)
			# Teleport tangga: snap proksi terus ke posisi baharu supaya tidak
			# meluncur jauh dari pintu/tangga, dan ikut arah hadap server.
			_posisi_sasaran[id] = pos
			_pos_terakhir_jauh[id] = pos
			nod2d.global_position = pos
			if nod2d is CharacterBody2D:
				(nod2d as CharacterBody2D).velocity = Vector2.ZERO
			var rot := float(data.get("rot", 0.0))
			var rot_visual := float(data.get("rot_visual", rot))
			if not data.has("rot_visual"):
				rot_visual = 0.0 if aksi == "turun" else (PI if aksi == "naik" else rot)
			_putaran_jauh[id] = {"rot": rot, "rot_visual": rot_visual}
			_putar_pemain_jauh(id, nod2d)
			_bergerak_jauh[id] = false


func _on_kesan_gate(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	if id == "" or id == NetworkManager.user_id:
		return
	var pos_lama := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var pos_baru := Vector2(float(data.get("nx", 0.0)), float(data.get("ny", 0.0)))
	_main_kesan_gate(pos_lama, false)
	Sfx.mainkan_di("teleport", pos_lama, -5.0)
	_main_kesan_gate(pos_baru, true)
	Sfx.mainkan_di("teleport", pos_baru, -10.0, 1.08)
	var nod = _pemain_jauh.get(id)
	if nod == null or not is_instance_valid(nod):
		return
	_posisi_sasaran[id] = pos_baru
	nod.global_position = pos_baru
	if not bool(_dalam_kapal_jauh.get(id, false)):
		nod.visible = true
	_kelip_badan_jauh(nod)

func _main_kesan_gate(pada: Vector2, muncul: bool) -> void:
	var kesan := KESAN_TELEPORT.new() as Node2D
	if kesan == null:
		return
	kesan.muncul = muncul
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	induk.add_child(kesan)
	kesan.global_position = pada

func _hentikan_kelip_badan_jauh(nod: Node2D) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.has_meta("kelip_tween"):
		var tw_lama = nod.get_meta("kelip_tween")
		if tw_lama is Tween and (tw_lama as Tween).is_valid():
			(tw_lama as Tween).kill()
		nod.remove_meta("kelip_tween")

## Pulihkan avatar pemain jauh kepada alpha penuh dan hentikan kilat lama.
func _pulihkan_alpha_penuh_jauh(nod: Node2D) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	_hentikan_kelip_badan_jauh(nod)
	nod.modulate = Color.WHITE

## Jika tiada tween kilat sedang berjalan, pastikan alpha tidak tersangkut < 1.
func _pastikan_alpha_penuh_jauh(nod: Node2D) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if not nod.has_meta("kelip_tween") and nod.modulate.a >= 1.0:
		return
	if nod.has_meta("kelip_tween"):
		var tw = nod.get_meta("kelip_tween")
		if tw is Tween and (tw as Tween).is_running():
			return
		nod.remove_meta("kelip_tween")
	if nod.modulate.a < 1.0:
		var warna: Color = nod.modulate
		warna.a = 1.0
		nod.modulate = warna

func _kelip_badan_jauh(nod: Node2D) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	_hentikan_kelip_badan_jauh(nod)
	nod.modulate = Color(2.0, 2.0, 2.0, 0.35)
	var tw := nod.create_tween()
	nod.set_meta("kelip_tween", tw)
	tw.tween_property(nod, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.12)
	# Sentiasa tamat pada alpha penuh, bukan nilai asal yang mungkin separuh pudar.
	tw.tween_property(nod, "modulate", Color.WHITE, 0.2)

## Id meteorit cermin daripada medan "lombong" mesej pos; "" bila tiada.
func _meteorit_dari_lombong(l) -> String:
	if typeof(l) != TYPE_DICTIONARY:
		return ""
	if not bool(l.get("hidup", false)):
		return ""
	var id := int(l.get("meteorit", 0))
	if id <= 0:
		return ""
	return str(id)

func _hentikan_semua_kesan_meteorit() -> void:
	for id_met in _meteorit_aktif_kesan.keys():
		_hentikan_kesan_meteorit(str(id_met))
	_meteorit_aktif_kesan.clear()

## Himpunan meteorit cermin yang sedang dilombong oleh pemain jauh.
## id_met -> id pemain. Dipakai untuk membersihkan kesan bila pemain
## berhenti atau putus.
var _meteorit_aktif_kesan: Dictionary = {} # id_met -> id_pemain

## Hentikan semua kesan meteorit yang pemainnya tiada dalam senarai aktif.
func _kemas_kini_kesan_meteorit(_delta: float) -> void:
	for id_met in _meteorit_aktif_kesan.keys():
		var id_pemain := str(_meteorit_aktif_kesan[id_met])
		var hidup := false
		if _pemain_jauh.has(id_pemain) and is_instance_valid(_pemain_jauh[id_pemain]):
			if str(_sasaran_meteorit_jauh.get(id_pemain, "")) == str(id_met):
				hidup = true
		if not hidup:
			_hentikan_kesan_meteorit(str(id_met))
			_meteorit_aktif_kesan.erase(id_met)
	# Gegaran berterusan untuk meteorit yang masih dilombong.
	for id_met in _meteorit_aktif_kesan.keys():
		var met = _meteorit.get(str(id_met))
		if met != null and is_instance_valid(met):
			_kemas_kini_meteorit_dilombong(met)
			_memas_kini_spark_meteorit(met)
	# Jika meteorit yang sedang dilombong hilang dari senarai (respawn/pecah),
	# tetapkan semula penanda supaya laporan pos seterusnya memulakan kesan.
	_padam_sasaran_hilang()

func _padam_sasaran_hilang() -> void:
	for id in _sasaran_meteorit_jauh.keys():
		var id_met := str(_sasaran_meteorit_jauh[id])
		if id_met != "" and not _meteorit.has(id_met):
			_sasaran_meteorit_jauh.erase(id)

## Setiap bingkai semasa dilombong: gegar kecil seperti ketukan gerudi.
func _kemas_kini_meteorit_dilombong(met: Node2D) -> void:
	if not met.has_method("gegar_dari_kapal"):
		return
	# Gegaran berterusan lembut; gegar_dari_kapal menetapkan kekuatan tetap.
	if not met.has_meta("_gegar_berterusan"):
		met.set_meta("_gegar_berterusan", true)
	met.call("gegar_dari_kapal")

## Mula mainkan kesan mine pada meteorit cermin yang sama macam single player:
## partikel percikan api (SparkVFX), kilat sprite pendek, dan gegaran.
func _mula_kesan_meteorit(id_met: String, met: Node2D, id_pemain: String) -> void:
	_meteorit_aktif_kesan[id_met] = id_pemain
	_kemas_kini_keretakan_meteorit(met)
	_kilat_meteorit(id_met)
	_kemas_kini_meteorit_dilombong(met)

## Pastikan SparkVFX meteorit cermin kekal emitting/visible semasa dilombong.
func _memas_kini_spark_meteorit(met: Node2D) -> void:
	var spark := met.get_node_or_null("SparkVFX") as CPUParticles2D
	if spark != null:
		if not spark.emitting:
			spark.emitting = true
		if not spark.visible:
			spark.visible = true

## Kilat putih pendek pada sprite meteorit, seperti _kilat() single player.
func _kilat_meteorit(id_met: String) -> void:
	var met = _meteorit.get(id_met)
	if met == null or not is_instance_valid(met):
		return
	var spark := met.get_node_or_null("SparkVFX") as CPUParticles2D
	if spark == null:
		spark = _cipta_percikan_meteorit(met)
	if spark != null:
		spark.emitting = true
		spark.visible = true
	var sprite := met.get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		sprite.modulate = WARNA_KILAT_METEORIT
	met.set_meta("_kilat_masa", MASA_KILAT_METEORIT)
	var balas := func():
		await get_tree().create_timer(MASA_KILAT_METEORIT).timeout
		if not is_instance_valid(met):
			return
		met.remove_meta("_kilat_masa")
		var sp := met.get_node_or_null("Sprite2D") as Sprite2D
		if sp != null:
			sp.modulate = Color.WHITE
		var pa := met.get_node_or_null("SparkVFX") as CPUParticles2D
		if pa != null and not _meteorit_aktif_kesan.has(id_met):
			pa.emitting = false
			pa.visible = false
	balas.call()

## Retak ikut HP semasa meteorit cermin dilombong.
func _kemas_kini_keretakan_meteorit(met: Node2D) -> void:
	if met.has_method("_kemas_kini_keretakan"):
		met.call("_kemas_kini_keretakan")

## Partikel api percikan untuk meteorit cermin (salinan tetapan SparkVFX
## meteorit single player).
func _cipta_percikan_meteorit(met: Node2D) -> CPUParticles2D:
	if _percikan_meteorit == null or not is_instance_valid(_percikan_meteorit):
		var contoh: CPUParticles2D = null
		var adegan_met := METEOR_SCENE.instantiate() as Node2D
		if adegan_met != null:
			contoh = adegan_met.get_node_or_null("SparkVFX") as CPUParticles2D
			if contoh != null:
				_percikan_meteorit = contoh.duplicate() as CPUParticles2D
			adegan_met.free()
	if _percikan_meteorit == null:
		return null
	var spark := _percikan_meteorit.duplicate() as CPUParticles2D
	spark.name = "SparkVFX"
	spark.emitting = false
	spark.visible = false
	met.add_child(spark)
	return spark

## Hentikan kesan semua meteorit (bila tiada pemain melombong / putus).
func _hentikan_kesan_meteorit(id_met: String) -> void:
	var met = _meteorit.get(id_met)
	if met != null and is_instance_valid(met):
		var spark := met.get_node_or_null("SparkVFX") as CPUParticles2D
		if spark != null:
			spark.emitting = false
			spark.visible = false
		var sprite := met.get_node_or_null("Sprite2D") as Sprite2D
		if sprite != null:
			sprite.modulate = Color.WHITE
		if met.has_method("hentikan_gegar"):
			met.call("hentikan_gegar")
		if met.has_method("_kemas_kini_keretakan"):
			met.call("_kemas_kini_keretakan")
	_meteorit_aktif_kesan.erase(id_met)

## Kesan respawn daripada server: mainkan animasi platform dan pastikan
## pemain tempatan berada di platform dalam BaseState (MP).
func _main_kesan_respawn(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	var id_saya := str(NetworkManager.user_id)
	# Pemain sendiri yang sedang melalui fade RespawnComponent: biarkan
	# RespawnComponent mainkan animasi + bunyi selepas skrin terang.
	var tunggu_fade := false
	if id == "" or id == id_saya:
		var pemain_f := _pemain_tempatan()
		if pemain_f != null:
			var rc_f = pemain_f.get_node_or_null("RespawnComponent")
			if rc_f != null and bool(rc_f.get("_is_respawning")):
				tunggu_fade = true
	if not tunggu_fade:
		_cetus_platform_spawn()
		Sfx.mainkan("respawn", -9.0)
	if id != "" and id != id_saya:
		var jauh_mati = _pemain_jauh.get(id)
		if jauh_mati != null and is_instance_valid(jauh_mati):
			var hc_far = jauh_mati.get_node_or_null("HealthComponent")
			if hc_far != null and hc_far.has_method("set_ikon_mati_aktif"):
				hc_far.call("set_ikon_mati_aktif", false)
		_mati_jauh.erase(id)
		return
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	var hc_respawn = pemain.get_node_or_null("HealthComponent")
	if hc_respawn != null and hc_respawn.has_method("set_ikon_mati_aktif"):
		hc_respawn.call("set_ikon_mati_aktif", false)
	var rc_respawn = pemain.get_node_or_null("RespawnComponent")
	if rc_respawn != null and rc_respawn.has_method("keluarkan_pemain_dari_kapal"):
		rc_respawn.call("keluarkan_pemain_dari_kapal")
	_tukar_pemain_ke_base(pemain)
	_samakan_sprite_state(pemain, "base")
	_letak_pemain_bebas(pemain, PlatformSpawn.POSISI_SPAWN)

## Popup visual "HP -1 due to hunger/thirsty" daripada server untuk pemain
## sendiri. Paparan sahaja: HP rasmi tidak diubah di sini.
func _main_kesan_status_popup(data: Dictionary) -> void:
	var id := str(data.get("id", "")).strip_edges()
	var id_saya := str(NetworkManager.user_id).strip_edges()
	# Popup mesti membawa id pemain ini; id kosong atau id pemain lain ditolak
	# supaya popup bot/NPC tidak muncul pada skrin pemain lain.
	if id == "" or id_saya == "" or id != id_saya:
		return
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	var teks := str(data.get("teks", ""))
	if teks == "":
		return
	DropComponent.tunjuk_popup_terapung(null, teks, pemain.global_position, self,
		DropComponent.WARNA_POPUP_TOLAK)

## Kesan luka/perisai pemain daripada server (pemilik dan semua pemerhati).
## HP rasmi sudah dikemas kini melalui mesej vital; di sini hanya visual:
## kilat luka + nombor damage, popup/kilau perisai, atau popup auto-pulih.
func _main_kesan_kerosakan(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	var id_saya := str(NetworkManager.user_id)
	var hc = null
	if id == "" or id == id_saya:
		var pemain := _pemain_tempatan()
		if pemain == null:
			return
		var k: Dictionary = _komponen_vital(pemain)
		hc = k.get("hc")
	else:
		var jauh = _pemain_jauh.get(id)
		if jauh == null or not is_instance_valid(jauh):
			if not _kesan_kerosakan_tertunda.has(id):
				_kesan_kerosakan_tertunda[id] = []
			(_kesan_kerosakan_tertunda[id] as Array).append(data.duplicate(true))
			return
		hc = jauh.get_node_or_null("HealthComponent")
	if hc == null or not hc.has_method("papar_kesan_kerosakan"):
		return
	if bool(data.get("mati", false)) and hc.has_method("set_ikon_mati_aktif"):
		hc.call("set_ikon_mati_aktif", true)
	var perisai := bool(data.get("perisai", false))
	if perisai:
		hc.call("papar_kesan_kerosakan", float(data.get("jumlah", 0.0)), true,
			int(data.get("baki_perisai", 0)), str(data.get("pulih", "")), bool(data.get("mati", false)))
	else:
		hc.call("papar_kesan_kerosakan", float(data.get("jumlah", 0.0)), false, 0,
			str(data.get("pulih", "")), bool(data.get("mati", false)))

func _papar_kesan_kerosakan_tertunda(id: String) -> void:
	if not _kesan_kerosakan_tertunda.has(id):
		return
	var senarai = _kesan_kerosakan_tertunda.get(id, [])
	_kesan_kerosakan_tertunda.erase(id)
	if typeof(senarai) != TYPE_ARRAY:
		return
	for data in senarai:
		if typeof(data) == TYPE_DICTIONARY:
			_main_kesan_kerosakan(data)

## Kapal kena serang (HP kapal ditolak server): papar kilat dan nombor damage
## di atas kapal yang kena, guna semula kesan singleplayer. Satu event server
## untuk semua klien; HP rasmi sudah dikemas kini melalui snapshot "kapal".
func _main_kesan_kapal_kerosakan(data: Dictionary) -> void:
	var jumlah := float(data.get("damage", 0.0))
	if jumlah <= 0.0:
		return
	var kid := str(int(data.get("kapal", data.get("id", 0))))
	var kapal = _kapal_server.get(kid)
	if kapal != null and is_instance_valid(kapal) and kapal.has_method("papar_kesan_kerosakan"):
		kapal.call("papar_kesan_kerosakan", jumlah)
		return
	# Fallback: kapal belum wujud di klien ini; papar di posisi kejadian.
	DamageNumber.tunjuk(self, Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0))), jumlah)

func _scene_lendir(jenis: String) -> PackedScene:
	match jenis:
		"raider":
			return LENDIR_RAIDER_SCENE
		"boss":
			return LENDIR_BOSS_SCENE
		_:
			return LENDIR_HUSK_SCENE

## Lendir musuh muncul: spawn scene lendir singleplayer yang sama dalam mod
## visual sahaja (tiada collision/damage tempatan; server yang urus kesan gameplay).
func _main_kesan_lendir_muncul(data: Dictionary) -> void:
	var id := int(data.get("id", 0))
	if id <= 0:
		return
	var id_s := str(id)
	if _lendir_mp.has(id_s):
		var lama = _lendir_mp.get(id_s)
		if lama != null and is_instance_valid(lama):
			return
		_lendir_mp.erase(id_s)
	var scene := _scene_lendir(str(data.get("jenis", "husk")))
	if scene == null:
		return
	var lendir := scene.instantiate() as Node2D
	if lendir == null:
		return
	# Bendera visual mesti ditetapkan sebelum masuk pokok supaya _ready tidak
	# menyambung body_entered dan tidak mengaktifkan collision.
	lendir.set("visual_mp", true)
	# Lapisan lendir ikut jenis penembak: raider luar (0), husk/boss dalam (1).
	if "id_lapisan_penembak" in lendir:
		lendir.set("id_lapisan_penembak", 0 if str(data.get("jenis", "husk")) == "raider" else 1)
	var arah := Vector2(float(data.get("dx", 1.0)), float(data.get("dy", 0.0)))
	if arah.length() > 0.001:
		arah = arah.normalized()
	else:
		arah = Vector2.RIGHT
	# Nilai kelajuan/jarak/hayat/umur ikut server supaya tempoh paparan sama.
	for medan in ["kelajuan", "jarak_maksimum", "hayat"]:
		if data.has(medan):
			lendir.set(medan, float(data[medan]))
	lendir.set("jarak_dilalui", float(data.get("jarak", 0.0)))
	lendir.set("masa_hidup", float(data.get("umur", 0.0)))
	lendir.set("arah", arah)
	var induk: Node = get_tree().current_scene
	if induk == null:
		induk = get_parent()
	if induk == null:
		lendir.queue_free()
		return
	induk.add_child(lendir)
	lendir.global_position = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	lendir.global_rotation = float(data.get("rot", arah.angle()))
	_lendir_mp[id_s] = lendir

## Lendir pecah di server: hentikan penerbangan visual dan main kesan pecah
## singleplayer (blob kembang, kilau/lingkaran, cebisan) tanpa double.
func _main_kesan_lendir_pecah(data: Dictionary) -> void:
	var id_s := str(int(data.get("id", 0)))
	var lendir = _lendir_mp.get(id_s)
	_lendir_mp.erase(id_s)
	if lendir == null or not is_instance_valid(lendir):
		return
	if bool(lendir.get("sudah_pecah")):
		return
	lendir.global_position = Vector2(float(data.get("x", lendir.global_position.x)),
		float(data.get("y", lendir.global_position.y)))
	var arah := Vector2(float(data.get("dx", 0.0)), float(data.get("dy", 0.0)))
	if arah.length() > 0.001:
		lendir.set("arah", arah.normalized())
	if lendir.has_method("_pecah"):
		lendir.call("_pecah")

## Sengat jauh ratu muncul di server: papar scene SengatRatu singleplayer
## sebagai cermin visual sahaja (gerak ikut kelajuan/arah yang sama).
func _main_kesan_ratu_sengat(data: Dictionary) -> void:
	var id := int(data.get("id", 0))
	if id <= 0:
		return
	var id_s := str(id)
	if _sengat_ratu.has(id_s):
		var lama = _sengat_ratu.get(id_s)
		if lama != null and is_instance_valid(lama):
			return
		_sengat_ratu.erase(id_s)
	var sengat := SENGAT_RATU_SCENE.instantiate() as Node2D
	if sengat == null:
		return
	sengat.set("visual_mp", true)
	var arah := Vector2(float(data.get("dx", 1.0)), float(data.get("dy", 0.0)))
	if arah.length() > 0.001:
		arah = arah.normalized()
	else:
		arah = Vector2.RIGHT
	for medan in ["kelajuan", "jarak_maksimum", "hayat"]:
		if data.has(medan):
			sengat.set(medan, float(data[medan]))
	sengat.set("arah", arah)
	sengat.name = "SengatRatuServer_%s" % id_s
	sengat.set_meta("dari_server", true)
	_dapat_bekas_musuh().add_child(sengat)
	sengat.global_position = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	sengat.global_rotation = arah.angle()
	_sengat_ratu[id_s] = sengat

func _main_kesan_ratu_sengat_luput(data: Dictionary) -> void:
	var id_s := str(int(data.get("id", 0)))
	var sengat = _sengat_ratu.get(id_s)
	_sengat_ratu.erase(id_s)
	if sengat == null or not is_instance_valid(sengat):
		return
	if bool(data.get("kena", false)):
		sengat.global_position = Vector2(float(data.get("x", sengat.global_position.x)),
			float(data.get("y", sengat.global_position.y)))
		if sengat.has_method("_percik"):
			sengat.call("_percik")
	sengat.queue_free()

## Sengatan melekat lebah/ratu mengenai pemain di server: main percikan
## kuning yang sama seperti singleplayer; goncang kamera jika pemain tempatan.
func _main_kesan_lebah_sengat_kena(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	Lebah.kesan_sengat_di(_dapat_bekas_musuh(), pos)
	var pemain := _pemain_tempatan()
	if pemain == null or not is_instance_valid(pemain):
		return
	if pemain.global_position.distance_to(pos) > 48.0:
		return
	var kamera = pemain.get_node_or_null("Camera2D")
	if kamera != null and kamera.has_method("goncang"):
		kamera.goncang(3.5, 0.22)

## Bunyi dari server (Sfx.mainkan/mainkan_di di server): main di klien.
func _main_kesan_bunyi(data: Dictionary) -> void:
	var nama := str(data.get("nama", ""))
	if nama == "":
		return
	var vol := float(data.get("vol", -6.0))
	var pic := float(data.get("pic", 1.0))
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if bool(data.get("pos", true)):
		Sfx.mainkan_di(nama, pos, vol, pic)
	else:
		Sfx.mainkan(nama, vol, pic)

## Bunyi siap baiki perabot bila HP dipulihkan server (sama singleplayer).
func _bunyi_baiki_siap(pos: Vector2) -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("baiki_siap", pos, -3.0)

## Kesan ketukan daripada mesej "lombong" server: meteorit yang dilombong
## berkelip sekejap dan bergegar, walaupun pemain belum menetap di sana.
func _main_kesan_lombong(data: Dictionary) -> void:
	# Lombong mob (mining ship) oleh pemain lain: main bunyi sahaja.
	if data.has("musuh"):
		var id_musuh := str(int(data.get("musuh", 0)))
		if id_musuh == "0" or id_musuh == "":
			return
		var musuh = _musuh.get(id_musuh)
		if musuh == null or not is_instance_valid(musuh):
			return
		# Bunyi gerudi gelung kapal diurus MiningShipActual.
		return
	var id_met := str(int(data.get("id", 0)))
	if id_met == "0" or id_met == "":
		return
	var met = _meteorit.get(id_met)
	if met == null or not is_instance_valid(met):
		return
	_kilat_meteorit(id_met)
	if met.has_method("gegar_dari_kapal"):
		met.call("gegar_dari_kapal")
	# Bunyi gerudi gelung diurus LombongVisual / MiningShipActual.

## Server beri drop untuk ketukan sah dengan `jumlah` ikut kadar singleplayer
## (Harvest Module menambah kuantiti ikut level). Pemain dalam Mining Ship
## menyimpan dalam inventori kapal di server; pemain berjalan kaki menyimpan
## dalam beg pemain. Popup "+N <nama>" guna jumlah sebenar yang diberi server
## untuk pemandu dan pemerhati; ikon dibaca dari ikon_path PNG atau scene item
## supaya slot inventori tidak pernah kosong/magenta.
func _on_drop_update(data: Dictionary) -> void:
	var mentah = data.get("item", null)
	if typeof(mentah) != TYPE_DICTIONARY:
		return
	var item: Dictionary = mentah
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return
	var nama := str(item.get("nama", "Item"))
	var scene_path := str(item.get("scene_path", ""))
	var jumlah := maxi(1, int(data.get("jumlah", 1)))
	var ikon_tex: Texture2D = SkripNetwork.ikon_item(item)
	if ikon_tex == null:
		return
	var kapal := _kapal_lombong_dipandu()
	if kapal != null and not bool(data.get("dari_mob", false)) \
			and not bool(data.get("dari_konsol", false)):
		# Mining Ship authoritatif server: item sudah disimpan dalam inventori
		# kapal di server dan snapshot "kapal" yang mengemas kini simpanan.
		# Jangan tambah dua kali di klien; popup "+N" tetap dipaparkan.
		if not kapal.has_meta("id_server"):
			var masuk: int = int(kapal.call("tambah_simpanan", {
				"id": id_item, "nama": nama, "ikon": ikon_tex, "scene_path": scene_path,
			}, jumlah))
			if masuk <= 0:
				return
	# Beg pemain: server sudah tambah ke inventori ikut email dan hantar mesej
	# "inventori"; _on_inventori_update yang isi beg (jangan tambah dua kali).
	var id_met := str(int(data.get("id", 0)))
	var pos_dunia := Vector2.ZERO
	if data.has("x") and data.has("y"):
		pos_dunia = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	else:
		var met = _meteorit.get(id_met)
		if met == null or not is_instance_valid(met):
			# Tiada posisi dunia yang sah: jangan papar popup di (0,0) atau
			# bucu skrin. Item sudah masuk inventori melalui server.
			return
		pos_dunia = (met as Node2D).global_position
	DropComponent.tunjuk_popup_terapung(ikon_tex, "+%d %s" % [jumlah, nama], pos_dunia, self)
	# Chime +1 mining/harvest. Drop mayat sudah berbunyi melalui
	# kesan mayat_harvest (kesan_ketuk_server) supaya tiada chime berganda.
	if bool(data.get("dari_lombong", false)) and not bool(data.get("dari_mayat", false)) \
			and not bool(data.get("dari_konsol", false)):
		Sfx.mainkan_di("dapat_item", pos_dunia, -4.0)

## Mining Ship tempatan yang sedang dipandu pemain (tool lombong hidup),
## atau null bila pemain berjalan kaki / tiada kapal.
func _kapal_lombong_dipandu() -> Node2D:
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or kapal.get_meta("dari_server", false):
			continue
		if not kapal.has_method("keadaan_lombong") or not kapal.has_method("dipandu"):
			continue
		if not bool(kapal.call("dipandu")):
			continue
		var k = kapal.call("keadaan_lombong")
		if typeof(k) == TYPE_DICTIONARY and bool(k.get("hidup", false)):
			return kapal as Node2D
	return null

func _buang_pemain_jauh(id: String) -> void:
	var nod = _pemain_jauh.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_pemain_jauh.erase(id)
	_dalam_kapal_jauh.erase(id)
	_lapisan_jauh.erase(id)
	_jantina_jauh.erase(id)
	_kepala_jauh.erase(id)
	_gaya_rambut_jauh.erase(id)
	_warna_kulit_jauh.erase(id)
	_warna_rambut_jauh.erase(id)
	var dron = _dron_pemain.get(id, null)
	if dron != null and is_instance_valid(dron):
		dron.queue_free()
	_dron_pemain.erase(id)
	_posisi_sasaran.erase(id)
	_state_jauh.erase(id)
	_putaran_jauh.erase(id)
	_lombong_jauh.erase(id)
	_bergerak_jauh.erase(id)
	_pos_terakhir_jauh.erase(id)
	_sasaran_meteorit_jauh.erase(id)
	_nama_pemain.erase(id)
	_perisai_jauh.erase(id)
	_cas_jauh.erase(id)
	_aurora_jauh.erase(id)
	_peralatan_jauh.erase(id)
	_tool_weapon_jauh.erase(id)
	_tool_weapon_upgrade_jauh.erase(id)
	_tool_weapon_dura_jauh.erase(id)
	_senjata_aktif_jauh.erase(id)
	_status_jauh.erase(id)
	_mati_jauh.erase(id)
	_kesan_kerosakan_tertunda.erase(id)
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_PEMAIN, str(id)))
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_LABEL, str(id)))
	_buang_label_nama(id)
	var kapal = _kapal_jauh.get(id)
	if kapal != null and is_instance_valid(kapal):
		kapal.queue_free()
	_kapal_jauh.erase(id)

func _on_dunia_update(data: Dictionary) -> void:
	_catat_snapshot()
	if data.has("mayat") and typeof(data["mayat"]) == TYPE_ARRAY:
		_segerakkan_mayat(data["mayat"])
	if data.has("konsol") and typeof(data["konsol"]) == TYPE_ARRAY:
		_kemas_kini_konsol_server(data["konsol"])
	var senarai = data.get("meteorit", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0" or wujud.has(id):
			continue
		wujud[id] = true
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var hp := int(item.get("hp", 10))
		var lama: Dictionary = _meteorit_sasaran.get(id, {})
		var pos_lama: Vector2 = lama.get("pos", Vector2.INF)
		var rot_lama := float(lama.get("rot", 999999.0))
		var hp_lama := int(lama.get("hp", -999999))
		var pos_berubah: bool = pos_lama.distance_squared_to(pos) > 0.000001
		var rot_berubah: bool = absf(rot_lama - rot) > 0.0001
		var hp_berubah: bool = hp_lama != hp
		var baru: bool = not _meteorit.has(id) or not is_instance_valid(_meteorit[id])
		_meteorit_sasaran[id] = {"pos": pos, "rot": rot, "hp": hp}
		var dekat := _objek_dekat(pos)
		if baru:
			_spawn_meteorit(id, pos, rot, hp)
			_catat_item(true, not dekat)
		elif not pos_berubah and not rot_berubah and not hp_berubah:
			_catat_item(false, not dekat, true)
		else:
			if hp_berubah:
				_kemas_kini_meteorit(_meteorit[id], hp)
			if not hp_berubah and not dekat:
				_catat_item(false, true, false)
			else:
				_catat_item(true, not dekat)
	for id in _meteorit.keys():
		if not wujud.has(id):
			_buang_meteorit(id)

func _dapat_bekas_meteorit() -> Node2D:
	if _bekas_meteorit != null and is_instance_valid(_bekas_meteorit):
		return _bekas_meteorit
	var nod := Node2D.new()
	nod.name = "MeteoritServer"
	get_parent().add_child(nod)
	_bekas_meteorit = nod
	return nod

func _spawn_meteorit(id: String, pos: Vector2, rot: float, hp: int) -> void:
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_METEORIT, id))
	var met := METEOR_SCENE.instantiate() as Node2D
	if met == null:
		return
	met.name = "MeteoritServer_%s" % id
	met.set_meta("dari_server", true)
	met.set_meta("id_server", id)
	met.set_meta(LapisanRef.META_ID_LAPISAN, LapisanRef.ID_LUAR)
	met.position = pos
	met.rotation = rot
	_dapat_bekas_meteorit().add_child(met)
	met.global_position = pos
	# Cermin visual sahaja: alat perlombongan tempatan tidak boleh ubah
	# meteorit server sehingga sync tindakan pemain dibuat kemudian.
	if met.is_in_group("Meteorit"):
		met.remove_from_group("Meteorit")
	# Kumpulan khas MP untuk had tembus Mining Ship klien (collision fizik
	# dengan meteorit/batu server kekal sama seperti singleplayer).
	met.add_to_group("MeteoritLombongMP")
	_kemas_kini_meteorit(met, hp)
	AnimasiMasukRef.mainkan(met, AnimasiMasukRef.JENIS_METEORIT)
	_meteorit[id] = met

func _kemas_kini_meteorit(nod, hp: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.get("hp") == null:
		return
	# Server pemilik HP: cermin tidak boleh naik semula (HP 0 = sudah pecah).
	var hp_semasa := int(nod.get("hp"))
	if hp_semasa <= 0:
		return
	nod.set("hp", hp)
	if nod.has_method("_kemas_kini_keretakan"):
		nod.call("_kemas_kini_keretakan")

func _gerakkan_meteorit(delta: float) -> void:
	for id in _meteorit.keys():
		_metrik_frame += 1
		var nod = _meteorit.get(id)
		if nod == null or not is_instance_valid(nod):
			continue
		var sasaran: Dictionary = _meteorit_sasaran.get(id, {})
		if sasaran.is_empty():
			continue
		var pos_asal: Vector2 = sasaran["pos"]
		var rot_sasaran := float(sasaran["rot"])
		var masa_snap := float(sasaran.get("masa", 0.0))
		var halaju: Vector2 = sasaran.get("halaju", Vector2.ZERO)
		var pos_sasaran := pos_asal
		if masa_snap > 0.0:
			var umur := Time.get_ticks_msec() / 1000.0 - masa_snap
			umur = clampf(umur, 0.0, 0.15)
			pos_sasaran = pos_asal + halaju * umur
		var jarak: float = nod.global_position.distance_to(pos_sasaran)
		var beza_rot: float = absf(angle_difference(nod.rotation, rot_sasaran))
		if jarak < 0.01 and beza_rot < 0.001:
			_metrik_frame_langkau += 1
			continue
		if not _boleh_papar_jauh(_kunci_jauh(KUNCI_JAUH_METEORIT, str(id)), pos_sasaran):
			_metrik_frame_langkau += 1
			continue
		if _dalam_snap_entiti() or jarak > JARAK_SNAP_ENTITI or not _objek_dekat(pos_sasaran):
			nod.global_position = pos_sasaran
			nod.rotation = rot_sasaran
		else:
			var laju := minf(1.0, 15.0 * delta)
			nod.global_position = nod.global_position.lerp(pos_sasaran, laju)
			nod.rotation = lerp_angle(nod.rotation, rot_sasaran, laju)

func _buang_meteorit(id: String) -> void:
	_hentikan_kesan_meteorit(id)
	var nod = _meteorit.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_meteorit.erase(id)
	_meteorit_sasaran.erase(id)
	_masa_papar_jauh.erase(_kunci_jauh(KUNCI_JAUH_METEORIT, id))

## Bina entri beg daripada data inventori server.
func _entri_inventori_server(item: Dictionary) -> Dictionary:
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return {}
	var bersih := {
		"id": id_item,
		"nama": str(item.get("nama", "Item")),
		"ikon": item.get("ikon", ""),
		"ikon_path": SkripNetwork.laluan_ikon_item(item),
		"scene_path": str(item.get("scene_path", "")),
		"kuantiti": max(1, int(item.get("kuantiti", 1))),
	}
	var ikon: Texture2D = SkripNetwork.ikon_item(bersih)
	if ikon == null:
		ikon = SkripNetwork.ikon_dari_scene(str(bersih["scene_path"]))
		if ikon == null:
			return {}
	var hasil := {"id": id_item, "nama": bersih["nama"], "ikon": ikon, "ikon_path": bersih["ikon_path"], "scene_path": bersih["scene_path"], "kuantiti": bersih["kuantiti"]}
	if typeof(item.get("masa_tamat", null)) == TYPE_ARRAY:
		hasil["masa_tamat"] = (item.get("masa_tamat") as Array).duplicate()
	if item.has("durability"):
		hasil["durability"] = int(item.get("durability", 100))
	var uid_item := str(item.get("uid", ""))
	if uid_item != "" and uid_item != "<null>":
		hasil["uid"] = uid_item
	if item.has("shield_damage"):
		hasil["shield_damage"] = float(item.get("shield_damage", 0.0))
	# Logik sama seperti SP: kekalkan lamp/upgrade_dura dan clamp ikut had Gun.
	DurabilityRef.siapkan(hasil, item)
	return hasil

## Isi beg pemain daripada inventori tersimpan server (email ini), sekali saja.
## Pemain baharu (senarai kosong) kekal dengan beg kosong, bukan beg lama.
func _pakai_inventori_tersimpan() -> void:
	if _inventori_tersimpan_dipaka:
		return
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	if not NetworkManager.aktif:
		return
	# Semak penanda NetworkManager: init mungkin sudah diproses sebelum
	# signal init_received sempat disambung (beg kosong sebelum mine pertama).
	_semak_init_dari_penanda()
	# Tunggu init dan mesej inventori berasingan tiba (atau init lama yang
	# masih membawa inventori).
	if not _init_diterima and not bool(NetworkManager.get("init_diterima")):
		return
	if not bool(NetworkManager.get("inventori_diterima")) \
			and not bool(NetworkManager.get("inventori_dari_init")):
		return
	_isikan_beg_daripada_server(NetworkManager.inventori_tersimpan)
	_inventori_tersimpan_dipaka = true
	print("[Multiplayer] Inventori tersimpan dipakai: %d jenis barang" % inv.senarai_barang.size())

## Ganti beg pemain dengan senarai inventori server (server pemilik sah).
func _isikan_beg_daripada_server(senarai_mentah) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var senarai: Array = senarai_mentah if typeof(senarai_mentah) == TYPE_ARRAY else []
	var baru: Array = []
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var entri := _entri_inventori_server(item)
		if not entri.is_empty():
			baru.append(entri)
	_mengemas_kini_inventori = true
	inv._memulihkan = true
	var lama: Array = inv.senarai_barang if inv.get("senarai_barang") != null else []
	lama.clear()
	lama.append_array(baru)
	inv.emit_signal("inventory_dikemaskini")
	inv._memulihkan = false
	_mengemas_kini_inventori = false

## Server hantar inventori baharu (selepas drop / buang / pindah): ganti beg.
## Server hantar keadaan smelter base (dikongsi). Smelter klien
## (_on_smelter_update dalam smelter_actual.gd) yang kemas kini paparan.
func _on_smelter_update(_data: Dictionary) -> void:
	pass

func _on_inventori_update(data: Dictionary) -> void:
	var senarai = data.get("items", [])
	if typeof(senarai) != TYPE_ARRAY:
		senarai = NetworkManager.inventori_tersimpan
	_isikan_beg_daripada_server(senarai)
	_inventori_tersimpan_dipaka = true

## Klien tempatan ubah beg (cth tolak_item dari UI): beritahu server, jangan
## hantar inventori penuh. Server yang sahkan dan pulangkan inventori baharu.
func _on_inventori_berubah() -> void:
	# InventoryManager sendiri sudah hantar inventori_buang (tolak_item) atau
	# inventori_minta (tambah_item). Di sini tiada apa-apa perlu dibuat supaya
	# tidak hantar mesej bertindih.
	pass

func _on_init_diterima(data) -> void:
	_init_diterima = true
	# Join/reconnect: buang nod/plan/entiti server-lama pada klien, terus
	# pakai state terkini (tanpa lerp). Snapshot penuh dihantar server masa join.
	_bersihkan_entiti_server_klien()
	_mula_snap_entiti()
	_bersihkan_state_server_klien()
	_pos_tersimpan_dipaka = false
	_grid_awal_diminta = false
	_minta_grid_awal()
	_pakai_grid(true)
	if not NetworkManager.inventori_dari_init and typeof(data) == TYPE_DICTIONARY and data.has("inventori"):
		NetworkManager.inventori_dari_init = true
	# Selaraskan semula flag apabila init tiba (termasuk login semula): beg
	# mesti diisi semula daripada inventori server, bukan ditinggal kosong.
	_inventori_tersimpan_dipaka = false
	_vital_dipaka = false
	# Terapkan HP/tenaga server sebelum beg (sama macam init).
	_pakai_vital()
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	# Server baharu hantar inventori dalam mesej berasingan selepas init.
	# Jangan kosongkan beg lama semasa menunggu mesej itu.
	var ada_inventori_init: bool = typeof(data) == TYPE_DICTIONARY and data.has("inventori")
	if not ada_inventori_init and not bool(NetworkManager.get("inventori_diterima")):
		return
	# Palang sementara: kemas kini UI tidak boleh menghantar inventori_minta
	# balik ke server semasa kita memulihkan beg.
	inv._memulihkan = true
	_isikan_beg_daripada_server(_senarai_inventori_init(data))
	inv._memulihkan = false
	_inventori_tersimpan_dipaka = true
	print("[Multiplayer] Inventori awal dipakai: %d jenis barang" % inv.senarai_barang.size())

## Senarai inventori daripada mesej init (server); guna inventori_tersimpan
## bila mesej init tiada medan inventori.
func _senarai_inventori_init(data) -> Array:
	if typeof(data) == TYPE_DICTIONARY and data.has("inventori") and typeof(data["inventori"]) == TYPE_ARRAY:
		return data["inventori"]
	return NetworkManager.inventori_tersimpan

## HP dan tenaga tempatan: server pemilik nilai rasmi. Komponen HP/tenaga
## klien tidak meregen/tolak sendiri; nilai datang dari mesej "vital" server.
func _komponen_vital(pemain: Node) -> Dictionary:
	var hc: Node = pemain.get_node_or_null("HealthComponent")
	var ec: Node = pemain.get_node_or_null("EnergyComponent")
	var sp: Node = pemain.get_node_or_null("StatusPemain")
	return {"hc": hc, "ec": ec, "sp": sp}

func _pakai_vital() -> void:
	if _vital_dipaka:
		return
	if not NetworkManager.aktif:
		return
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	_semak_init_dari_penanda()
	if not _init_diterima and not bool(NetworkManager.get("init_diterima")):
		return
	var vital: Dictionary = NetworkManager.vital_tersimpan
	if vital.is_empty():
		return
	_vital_dipaka = true
	var k: Dictionary = _komponen_vital(pemain)
	var hc = k["hc"]
	var ec = k["ec"]
	var sp = k["sp"]
	if hc != null:
		hc.set("rangkaian", true)
		if "hp" in hc and "max_hp" in hc:
			hc.set("max_hp", maxi(int(vital.get("max_hp", hc.get("max_hp"))), 1))
		hc.call("pakai_hp_server", int(vital.get("hp", 1)), bool(vital.get("mati", false)), float(vital.get("baki_mati", 0.0)))
	if ec != null:
		ec.set("rangkaian", true)
		ec.set("_regen_server", true)
		if "max_energy" in ec:
			ec.set("max_energy", maxf(float(vital.get("max_energy", ec.get("max_energy"))), 1.0))
		ec.call("pakai_nilai_server", float(vital.get("tenaga", 0.0)))
	if sp != null:
		sp.set("rangkaian", true)
		sp.call("pakai_nilai_server", float(vital.get("hunger", float(sp.get("hunger")))),
			float(vital.get("thirsty", float(sp.get("thirsty")))),
			float(vital.get("pulih_hunger", 0.0)), float(vital.get("pulih_thirsty", 0.0)),
			float(vital.get("oxygen", float(sp.get("oxygen")))),
			float(vital.get("baki_oxygen", -1.0)))
		if "o2_supply_aktif" in sp:
			sp.set("o2_supply_aktif", bool(vital.get("o2_supply", false)))
	print("[Multiplayer] HP/tenaga server dipakai: hp=%d tenaga=%.1f" % [
		int(vital.get("hp", 0)), float(vital.get("tenaga", 0.0))])

## Terima nilai rasmi HP/tenaga dari server (init dan setiap perubahan).
func _pakai_grid(snap: bool = false) -> void:
	var data = NetworkManager.grid_tersimpan
	if typeof(data) != TYPE_DICTIONARY or data.is_empty():
		return
	var grid = get_parent().get_node_or_null("BuildGrid")
	if grid == null:
		return
	grid.call("muat_data_save", data, snap)

func _on_grid_update(data) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var payload = data.get("data", data)
	if typeof(payload) != TYPE_DICTIONARY or payload.is_empty():
		return
	NetworkManager.grid_tersimpan = payload
	var grid = get_parent().get_node_or_null("BuildGrid")
	if grid == null:
		return
	grid.call("muat_data_save", payload, _dalam_snap_entiti())

func _pakai_power() -> void:
	var data = NetworkManager.power_tersimpan
	if typeof(data) != TYPE_DICTIONARY or data.is_empty():
		return
	_pakai_keadaan_power(data)

func _on_ralat_server(mesej: String) -> void:
	print("[MP] Ralat server: ", mesej)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan"):
		sfx.mainkan("rancang_gagal", -5.0)
	# Reset rancangan yang sedang membina supaya plan kekal boleh ditekan semula.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r):
			continue
		var rc = r.get("rancangan")
		if rc != null and rc.has_method("reset_bina_mp"):
			rc.call("reset_bina_mp")

func _on_power_update(data) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var payload = data.get("data", data)
	if typeof(payload) != TYPE_DICTIONARY or payload.is_empty():
		return
	if _power_payload_terakhir != null and payload == _power_payload_terakhir:
		_catat_item(false, false, true)
		return
	_power_payload_terakhir = payload
	NetworkManager.power_tersimpan = payload
	_pakai_keadaan_power(payload)
	_catat_item(true)

func _pakai_keadaan_power(payload: Dictionary) -> void:
	var senarai = payload.get("inverters", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	for info in senarai:
		if typeof(info) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(info.get("x", 0.0)), float(info.get("y", 0.0)))
		for inv in get_tree().get_nodes_in_group("PowerInverter"):
			if not is_instance_valid(inv) or not (inv is Node2D):
				continue
			if (inv as Node2D).global_position.distance_to(pos) > 4.0:
				continue
			var berubah := false
			var supply := float(info.get("supply", 0.0))
			var req := float(info.get("req", 0.0))
			var baki := float(info.get("baki", 0.0))
			if "total_power_supply" in inv and float(inv.total_power_supply) != supply:
				inv.total_power_supply = supply
				berubah = true
			if "total_power_requirement" in inv and float(inv.total_power_requirement) != req:
				inv.total_power_requirement = req
				berubah = true
			if "baki_tenaga" in inv and float(inv.baki_tenaga) != baki:
				inv.baki_tenaga = baki
				berubah = true
			if berubah and inv.has_method("_kemas_kini_paparan_skrin"):
				inv._kemas_kini_paparan_skrin()
			break
		# Inverter baharu hanya dicipta melalui snapshot/kesan bina, bukan
		# laluan kuasa berasingan, supaya semua objek ikut laluan yang sama.

func _on_vital_update(vital) -> void:
	if typeof(vital) != TYPE_DICTIONARY:
		return
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	var k: Dictionary = _komponen_vital(pemain)
	var hc = k["hc"]
	var ec = k["ec"]
	var sp = k["sp"]
	if hc == null or ec == null:
		return
	hc.set("rangkaian", true)
	ec.set("rangkaian", true)
	ec.set("_regen_server", true)
	if "max_hp" in hc:
		hc.set("max_hp", maxi(int(vital.get("max_hp", hc.get("max_hp"))), 1))
	hc.call("pakai_hp_server", int(vital.get("hp", 1)), bool(vital.get("mati", false)), float(vital.get("baki_mati", 0.0)))
	if "max_energy" in ec:
		ec.set("max_energy", maxf(float(vital.get("max_energy", ec.get("max_energy"))), 1.0))
	ec.call("pakai_nilai_server", float(vital.get("tenaga", 0.0)))
	if sp != null:
		sp.set("rangkaian", true)
		sp.call("pakai_nilai_server", float(vital.get("hunger", float(sp.get("hunger")))),
			float(vital.get("thirsty", float(sp.get("thirsty")))),
			float(vital.get("pulih_hunger", 0.0)), float(vital.get("pulih_thirsty", 0.0)),
			float(vital.get("oxygen", float(sp.get("oxygen")))),
			float(vital.get("baki_oxygen", -1.0)))
		if "o2_supply_aktif" in sp:
			sp.set("o2_supply_aktif", bool(vital.get("o2_supply", false)))
	_vital_dipaka = true

## Hantar tindakan/tolakan HP-tenaga ke server. Server yang sahkan.
## Pulang true bila permintaan dihantar (untuk kelulusan segera tembakan).
func hantar_vital(aksi: Dictionary) -> bool:
	if not NetworkManager.aktif or not NetworkManager.is_ready:
		return false
	if not NetworkManager.mod_server and NetworkManager.socket == null:
		return false
	var mesej := aksi.duplicate()
	mesej["type"] = "vital_gerak"
	NetworkManager.send(mesej)
	return true

func _on_terputus() -> void:
	# Tiada auto-reconnect: papar alert CONNECTION LOST serta-merta dan bersihkan
	# entiti pihak server. Pemain perlu kembali ke menu dan sambung manual.
	_tunjuk_notis_terputus()
	_init_diterima = false
	_pos_tersimpan_dipaka = false
	_inventori_tersimpan_dipaka = false
	_vital_dipaka = false
	_bersihkan_entiti_server_klien()
	_mula_snap_entiti()

## Buang semua entiti cermin milik server (pemain jauh, meteorit, musuh,
## mayat, peluru dron, kapal) dan reset state sync. Dipanggil bila putus dan
## bila init/reconnect tiba supaya tiada nod lama bergerak ke posisi baharu.
func _bersihkan_entiti_server_klien() -> void:
	_hentikan_semua_kesan_meteorit()
	_kapal_item_terakhir.clear()
	_kapal_tertunda.clear()
	_kesan_state_terakhir.clear()
	_kesan_state_tertunda.clear()
	_sarang_terakhir = null
	_mayat_state_terakhir.clear()
	_power_payload_terakhir = null
	_turret_state_sig.clear()
	_turret_state_tertunda.clear()
	_paksa_apply_kesan.clear()
	_masa_papar_jauh.clear()
	for pid in _peluru_dron.keys():
		_buang_peluru_dron(int(pid))
	_peluru_dron.clear()
	for pid in _peluru_ship.keys():
		_buang_peluru_ship(int(pid))
	_peluru_ship.clear()
	for pid in _peluru_turret.keys():
		_buang_peluru_turret(int(pid))
	_peluru_turret.clear()
	_sarang_server.clear()
	_sentuh_sarang.clear()
	for id in _pemain_jauh.keys():
		_buang_pemain_jauh(str(id))
	_pemain_jauh.clear()
	_dalam_kapal_jauh.clear()
	_lapisan_jauh.clear()
	_posisi_sasaran.clear()
	_state_jauh.clear()
	_putaran_jauh.clear()
	_lombong_jauh.clear()
	_bergerak_jauh.clear()
	_pos_terakhir_jauh.clear()
	_sasaran_meteorit_jauh.clear()
	_nama_pemain.clear()
	_status_jauh.clear()
	_mati_jauh.clear()
	_aurora_jauh.clear()
	_peralatan_jauh.clear()
	_tool_weapon_jauh.clear()
	_tool_weapon_upgrade_jauh.clear()
	_tool_weapon_dura_jauh.clear()
	_senjata_aktif_jauh.clear()
	_jantina_jauh.clear()
	_kepala_jauh.clear()
	_gaya_rambut_jauh.clear()
	_warna_kulit_jauh.clear()
	_warna_rambut_jauh.clear()
	for id in _meteorit.keys():
		_buang_meteorit(str(id))
	_meteorit.clear()
	_meteorit_sasaran.clear()
	for id_k in _konsol_server.keys().duplicate():
		_buang_konsol_server(int(id_k))
	_konsol_server.clear()
	_sentuh_konsol.clear()
	for id in _musuh.keys():
		_buang_musuh(str(id))
	_musuh.clear()
	_musuh_sasaran.clear()
	_kosongkan_spawn_musuh_tertunda()
	for id in _mayat_server.keys():
		_buang_mayat_server(str(id))
	_mayat_server.clear()
	_sentuh_mayat.clear()
	_musuh_mati.clear()
	_musuh_aktif.clear()
	_ikan_mati_tertunda.clear()
	_bersihkan_kumpulan_muzik_musuh()
	_hentikan_muzik_lawan_mp()
	_dron_pending.clear()
	for id in _label_nama.keys():
		var lbl = _label_nama[id]
		if lbl != null and is_instance_valid(lbl):
			lbl.queue_free()
	_label_nama.clear()
	for id in _kapal_jauh.keys():
		var kapal = _kapal_jauh[id]
		if kapal != null and is_instance_valid(kapal):
			kapal.queue_free()
	_kapal_jauh.clear()
	for id in _kapal_server.keys():
		var kapal_srv = _kapal_server[id]
		if kapal_srv != null and is_instance_valid(kapal_srv):
			kapal_srv.queue_free()
	_kapal_server.clear()
	_kapal_hapus_id.clear()
	for id in _beg_server.keys():
		var beg_srv = _beg_server[id]
		if beg_srv != null and is_instance_valid(beg_srv):
			beg_srv.queue_free()
	_beg_server.clear()
	for id in _lendir_mp.keys():
		var lendir = _lendir_mp[id]
		if lendir != null and is_instance_valid(lendir):
			lendir.queue_free()
	_lendir_mp.clear()
	for id in _sengat_ratu.keys():
		var sengat = _sengat_ratu[id]
		if sengat != null and is_instance_valid(sengat):
			sengat.queue_free()
	_sengat_ratu.clear()

## Mulakan tempoh snap: semua entiti terus ke posisi terkini, tiada lerp.
## Grid juga berhenti melicinkan kemajuan dari nilai lama.
func _mula_snap_entiti() -> void:
	_snap_entiti_sehingga = Time.get_unix_time_from_system() + MASA_SNAP_ENTITI
	var ibu := get_parent()
	if ibu == null:
		return
	var grid = ibu.get_node_or_null("BuildGrid")
	if grid != null and grid.has_method("reset_kemajuan_klien"):
		grid.call("reset_kemajuan_klien")

func _dalam_snap_entiti() -> bool:
	return Time.get_unix_time_from_system() <= _snap_entiti_sehingga

## Papar dialog "CONNECTION LOST" supaya pemain tahu sambungan sudah putus.
## Satu dialog sahaja; guna gaya TemaPerabot yang sama dengan menu lain.
func _tunjuk_notis_terputus() -> void:
	if has_node("NotisTerputus"):
		return
	var lapis := CanvasLayer.new()
	lapis.set_script(load("res://scene/ui/NotisTerputus.gd"))
	add_child(lapis)

func _bersihkan_state_server_klien() -> void:
	BahanBinaan.mp_storage_unlock = false
	var rs_ref = load("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
	if rs_ref != null:
		rs_ref.reset_unlock_sesi()
	# Buang plan hijau inverter/solar/smelter/charger yang mungkin tersangkut dari sesi/join lama.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		var laluan_r := _laluan_rancangan(r)
		if laluan_r.contains("PowerInverter") or laluan_r.contains("SolarModule") or laluan_r.contains("Smelter") or laluan_r.contains("Kitchen") or laluan_r.contains("ChargingStation") or laluan_r.contains("Fabricator") or laluan_r.contains("Storage") or laluan_r.contains("Turret") or laluan_r.contains("ResearchTable") or laluan_r.contains("SpaceFactory") or laluan_r.contains("OxygenDiffuser") or laluan_r.contains("BeeHive"):
			r.queue_free()
	# Buang inverter/solar yang pernah dispawn oleh server (akan diganti oleh snapshot).
	var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
	for s in get_tree().get_nodes_in_group("SolarModule"):
		if not is_instance_valid(s) or not (s is Node2D):
			continue
		if bool(s.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_solar(s)
			s.queue_free()
	for inv in get_tree().get_nodes_in_group("PowerInverter"):
		if not is_instance_valid(inv) or not (inv is Node2D):
			continue
		if bool(inv.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_inverter(inv)
			inv.queue_free()
	# Buang smelter pemain yang pernah dispawn oleh server (akan diganti oleh snapshot).
	for sm in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(sm) or not (sm is Node2D):
			continue
		if bool(sm.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(sm)
			sm.queue_free()
	# Buang charging station yang pernah dispawn oleh server (akan diganti oleh snapshot).
	for cs in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(cs) or not (cs is Node2D):
			continue
		if bool(cs.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(cs)
			cs.queue_free()
	# Buang storage yang pernah dispawn oleh server (akan diganti oleh snapshot).
	for st in get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(st) or not (st is Node2D):
			continue
		if bool(st.get_meta("server_spawned", false)):
			st.queue_free()
	# Buang turret yang pernah dispawn oleh server (akan diganti oleh snapshot).
	for turret in get_tree().get_nodes_in_group("Turret"):
		if not is_instance_valid(turret) or not (turret is Node2D):
			continue
		if bool(turret.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(turret)
			turret.queue_free()
	# Buang meja penyelidikan yang pernah dispawn oleh server (akan diganti snapshot).
	for rs in get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(rs) or not (rs is Node2D):
			continue
		if bool(rs.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(rs)
			rs.queue_free()
	# Buang kilang angkasa yang pernah dispawn oleh server (akan diganti snapshot).
	for kf in get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(kf) or not (kf is Node2D):
			continue
		if bool(kf.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(kf)
			kf.queue_free()
	# Buang Bee Hive yang pernah dispawn oleh server (akan diganti snapshot).
	for bh in get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(bh) or not (bh is Node2D):
			continue
		if bool(bh.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_perabot(bh)
			bh.queue_free()

	# Buang plan charger/storage hijau yang mungkin tersangkut.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		var lr := _laluan_rancangan(r)
		if lr.contains("ChargingStation") or lr.contains("Fabricator") or lr.contains("Storage") or lr.contains("Turret") or lr.contains("ResearchTable"):
			r.queue_free()
	for od in get_tree().get_nodes_in_group("OxygenDiffuser"):
		if not is_instance_valid(od) or not (od is Node2D):
			continue
		if bool(od.get_meta("server_spawned", false)):
			if pg != null:
				pg.nyahdaftar_diffuser(od)
			od.queue_free()
	# Reset registry kuasa supaya nod lama tidak dikira.
	if pg != null and pg.has_method("reset"):
		pg.reset()

func _minta_snapshot_binaan() -> void:
	if not NetworkManager.aktif:
		return
	NetworkManager.send({"type": "minta_snapshot_binaan"})

func _on_snapshot_binaan(data: Dictionary) -> void:
	# Pulihkan state binaan dari snapshot server terkini (terus, tanpa animasi).
	_mula_snap_entiti()
	_bersihkan_state_server_klien()
	var inv_arr = data.get("inverter", [])
	if inv_arr is Array:
		for _ib in inv_arr:
			if typeof(_ib) != TYPE_DICTIONARY:
				continue
			_main_kesan_inverter_bina({"x": float(_ib.get("x", 0.0)), "y": float(_ib.get("y", 0.0)), "rot": int(_ib.get("rot", 0))})
	var plan_inv_arr = data.get("plan_inverter", [])
	if plan_inv_arr is Array:
		for _pp in plan_inv_arr:
			if typeof(_pp) != TYPE_DICTIONARY:
				continue
			_main_kesan_inverter_plan({"x": float(_pp.get("x", 0.0)), "y": float(_pp.get("y", 0.0))})
	var solar_arr = data.get("solar", [])
	if solar_arr is Array:
		for _sp in solar_arr:
			if typeof(_sp) != TYPE_DICTIONARY:
				continue
			_main_kesan_solar_bina({"x": float(_sp.get("x", 0.0)), "y": float(_sp.get("y", 0.0)), "hp": int(_sp.get("hp", 2)), "rot": int(_sp.get("rot", 0))})
	var plan_solar_arr = data.get("plan_solar", [])
	if plan_solar_arr is Array:
		for _spl in plan_solar_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_solar_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var plan_smelter_arr = data.get("plan_smelter", [])
	if plan_smelter_arr is Array:
		for _spl in plan_smelter_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_smelter_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var plan_charging_station_arr = data.get("plan_charging_station", [])
	if plan_charging_station_arr is Array:
		for _spl in plan_charging_station_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_charging_station_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var plan_fabricator_arr = data.get("plan_fabricator", [])
	if plan_fabricator_arr is Array:
		for _spl in plan_fabricator_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_fabricator_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var plan_kitchen_arr = data.get("plan_kitchen", [])
	if plan_kitchen_arr is Array:
		for _spl in plan_kitchen_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_kitchen_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var plan_oxygen_diffuser_arr = data.get("plan_oxygen_diffuser", [])
	if plan_oxygen_diffuser_arr is Array:
		for _pod in plan_oxygen_diffuser_arr:
			if typeof(_pod) == TYPE_DICTIONARY:
				_main_kesan_oxygen_diffuser_plan({"x": float(_pod.get("x", 0.0)), "y": float(_pod.get("y", 0.0)), "rot": int(_pod.get("rot", 0))})
	var oxygen_diffuser_arr = data.get("oxygen_diffuser", [])
	if oxygen_diffuser_arr is Array:
		for _od in oxygen_diffuser_arr:
			if typeof(_od) == TYPE_DICTIONARY:
				_main_kesan_oxygen_diffuser_bina({"x": float(_od.get("x", 0.0)), "y": float(_od.get("y", 0.0)), "rot": int(_od.get("rot", 0))})

	var plan_bee_hive_arr = data.get("plan_bee_hive", [])
	if plan_bee_hive_arr is Array:
		for _pbh in plan_bee_hive_arr:
			if typeof(_pbh) == TYPE_DICTIONARY:
				_main_kesan_bee_hive_plan({"x": float(_pbh.get("x", 0.0)), "y": float(_pbh.get("y", 0.0)), "rot": int(_pbh.get("rot", 0))})
	var bee_hive_arr = data.get("bee_hive", [])
	if bee_hive_arr is Array:
		for _bh in bee_hive_arr:
			if typeof(_bh) == TYPE_DICTIONARY:
				_main_kesan_bee_hive_bina({"x": float(_bh.get("x", 0.0)), "y": float(_bh.get("y", 0.0)), "rot": int(_bh.get("rot", 0)), "tugasan": _bh.get("tugasan", {})})
	var charging_station_arr = data.get("charging_station", [])
	if charging_station_arr is Array:
		for _cs in charging_station_arr:
			if typeof(_cs) != TYPE_DICTIONARY:
				continue
			_main_kesan_charging_station_bina({"x": float(_cs.get("x", 0.0)), "y": float(_cs.get("y", 0.0)), "hp": int(_cs.get("hp", 2)), "rot": int(_cs.get("rot", 0))})
	var fabricator_pemain_arr = data.get("fabricator_pemain", [])
	if fabricator_pemain_arr is Array:
		for _fp in fabricator_pemain_arr:
			if typeof(_fp) != TYPE_DICTIONARY:
				continue
			_main_kesan_fabricator_bina({"x": float(_fp.get("x", 0.0)), "y": float(_fp.get("y", 0.0)), "hp": int(_fp.get("hp", 2)), "craft": _fp.get("craft", {}), "rot": int(_fp.get("rot", 0))})
	var plan_upgrade_station_arr = data.get("plan_upgrade_station", [])
	if plan_upgrade_station_arr is Array:
		for _pus in plan_upgrade_station_arr:
			if typeof(_pus) != TYPE_DICTIONARY:
				continue
			_main_kesan_upgrade_station_plan({"x": float(_pus.get("x", 0.0)), "y": float(_pus.get("y", 0.0))})
	var upgrade_station_arr = data.get("upgrade_station", [])
	if upgrade_station_arr is Array:
		for _us in upgrade_station_arr:
			if typeof(_us) != TYPE_DICTIONARY:
				continue
			_main_kesan_upgrade_station_bina({"x": float(_us.get("x", 0.0)), "y": float(_us.get("y", 0.0)), "hp": int(_us.get("hp", 2)), "rot": int(_us.get("rot", 0))})
	var kitchen_pemain_arr = data.get("kitchen_pemain", [])
	if kitchen_pemain_arr is Array:
		for _kp in kitchen_pemain_arr:
			if typeof(_kp) != TYPE_DICTIONARY:
				continue
			_main_kesan_kitchen_bina({"x": float(_kp.get("x", 0.0)), "y": float(_kp.get("y", 0.0)), "hp": int(_kp.get("hp", 2)), "craft": _kp.get("craft", {}), "rot": int(_kp.get("rot", 0))})
	var fabricator_neutral_arr = data.get("fabricator_neutral", [])
	if fabricator_neutral_arr is Array:
		for _fn in fabricator_neutral_arr:
			if typeof(_fn) != TYPE_DICTIONARY:
				continue
			_main_kesan_fabricator_state({"x": float(_fn.get("x", 0.0)), "y": float(_fn.get("y", 0.0)), "keadaan": _fn.get("keadaan", {})})
	var kitchen_neutral_arr = data.get("kitchen_neutral", [])
	if kitchen_neutral_arr is Array:
		for _kn in kitchen_neutral_arr:
			if typeof(_kn) != TYPE_DICTIONARY:
				continue
			_main_kesan_kitchen_state({"x": float(_kn.get("x", 0.0)), "y": float(_kn.get("y", 0.0)), "keadaan": _kn.get("keadaan", {})})
	var smelter_pemain_arr = data.get("smelter_pemain", [])
	if smelter_pemain_arr is Array:
		for _sm in smelter_pemain_arr:
			if typeof(_sm) != TYPE_DICTIONARY:
				continue
			_main_kesan_smelter_bina({"x": float(_sm.get("x", 0.0)), "y": float(_sm.get("y", 0.0)), "hp": int(_sm.get("hp", 2)), "rot": int(_sm.get("rot", 0))})
	var plan_storage_arr = data.get("plan_storage", [])
	if plan_storage_arr is Array:
		for _spl in plan_storage_arr:
			if typeof(_spl) != TYPE_DICTIONARY:
				continue
			_main_kesan_storage_plan({"x": float(_spl.get("x", 0.0)), "y": float(_spl.get("y", 0.0))})
	var storage_arr = data.get("storage", [])
	if storage_arr is Array:
		for _st in storage_arr:
			if typeof(_st) != TYPE_DICTIONARY:
				continue
			_main_kesan_storage_bina({
				"x": float(_st.get("x", 0.0)),
				"y": float(_st.get("y", 0.0)),
				"hp": int(_st.get("hp", 2)),
				"simpanan": _st.get("simpanan", []),
				"rot": int(_st.get("rot", 0)),
			})
	var plan_turret_arr = data.get("plan_turret", [])
	if plan_turret_arr is Array:
		for _pt in plan_turret_arr:
			if typeof(_pt) != TYPE_DICTIONARY:
				continue
			_main_kesan_turret_plan({"x": float(_pt.get("x", 0.0)), "y": float(_pt.get("y", 0.0))})
	var turret_arr = data.get("turret", [])
	if turret_arr is Array:
		for _tr in turret_arr:
			if typeof(_tr) != TYPE_DICTIONARY:
				continue
			_main_kesan_turret_bina({"x": float(_tr.get("x", 0.0)), "y": float(_tr.get("y", 0.0)), "hp": int(_tr.get("hp", 15)), "hp_maks": 15, "rotasi": int(_tr.get("rot", 0))})
	var plan_research_arr = data.get("plan_research", [])
	if plan_research_arr is Array:
		for _pr in plan_research_arr:
			if typeof(_pr) != TYPE_DICTIONARY:
				continue
			_main_kesan_research_plan({"x": float(_pr.get("x", 0.0)), "y": float(_pr.get("y", 0.0))})
	var research_arr = data.get("research", [])
	if research_arr is Array:
		for _rs in research_arr:
			if typeof(_rs) != TYPE_DICTIONARY:
				continue
			_main_kesan_research_bina({"x": float(_rs.get("x", 0.0)), "y": float(_rs.get("y", 0.0)), "hp": int(_rs.get("hp", 2)), "hp_maks": int(_rs.get("hp_maks", _rs.get("hp", 2))), "rot": int(_rs.get("rot", 0))})
	var penyelidikan_snap = data.get("penyelidikan", {})
	if typeof(penyelidikan_snap) == TYPE_DICTIONARY and not (penyelidikan_snap as Dictionary).is_empty():
		_main_kesan_research_state(penyelidikan_snap)
	var penyelidikan_storan_snap = data.get("penyelidikan_storan", [])
	if penyelidikan_storan_snap is Array:
		_main_kesan_research_storage_state({"senarai": penyelidikan_storan_snap})
	var plan_factory_arr = data.get("plan_factory", [])
	if plan_factory_arr is Array:
		for _pf in plan_factory_arr:
			if typeof(_pf) != TYPE_DICTIONARY:
				continue
			_main_kesan_factory_plan({"x": float(_pf.get("x", 0.0)), "y": float(_pf.get("y", 0.0))})
	var factory_arr = data.get("factory", [])
	if factory_arr is Array:
		for _fa in factory_arr:
			if typeof(_fa) != TYPE_DICTIONARY:
				continue
			_main_kesan_factory_bina({
				"x": float(_fa.get("x", 0.0)), "y": float(_fa.get("y", 0.0)),
				"hp": int(_fa.get("hp", 2)), "hp_maks": int(_fa.get("hp_maks", _fa.get("hp", 2))),
				"hologram": _fa.get("hologram", {}),
				"rot": int(_fa.get("rot", 0)),
			})

func _main_kesan_perabot_putar(_data: Dictionary) -> void:
	# Perabot siap tidak boleh diputar; kesan lama diabaikan.
	return

func _main_kesan_smelter_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if str(s.get("nama_stesen")) == "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var smelter_script = load("res://scene/level_3/build_system/smelter/smelter_actual.gd")
			if bahan_script != null and smelter_script != null and smelter_script.has_method("kos_bina_data"):
				var kos := []
				for d in smelter_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_smelter_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if str(s.get("nama_stesen")) == "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_charging_station_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_charging_station_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("StesenCas"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var charger_script = load("res://scene/level_3/build_system/ChargingStation/ChargingStationActual.gd")
			if bahan_script != null and charger_script != null and charger_script.has_method("kos_bina_data"):
				var kos := []
				for d in charger_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_fabricator_state(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var keadaan = data.get("keadaan", {})
	if typeof(keadaan) != TYPE_DICTIONARY:
		return
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		var neutral := s.is_in_group("PerabotNeutral")
		if not bool(s.get_meta("server_spawned", false)) and not neutral:
			continue
		if str(s.get("nama_stesen")) != "Fabricator":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		if s.has_method("_pakai_keadaan"):
			s.call("_pakai_keadaan", keadaan)

func _main_kesan_fabricator_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Fabricator":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_fabricator_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Fabricator":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var fab_script = load("res://scene/level_3/build_system/fabricator/fabricator_actual.gd")
			if bahan_script != null and fab_script != null and fab_script.has_method("kos_bina_data"):
				var kos := []
				for d in fab_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_kitchen_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			if _laluan_rancangan(r).contains("Kitchen"):
				r.queue_free()
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var kitchen := scene.instantiate() as Node2D
	kitchen.set_meta("server_spawned", true)
	induk.add_child(kitchen)
	kitchen.global_position = pos
	JADUAL.guna_putaran(kitchen, int(data.get("rotasi", data.get("rot", 0))))
	var hp_val := int(data.get("hp", 2))
	kitchen.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	kitchen.set_meta("hp_sasaran_maks", hpmax)
	var craft = data.get("craft", {})
	if not (typeof(craft) == TYPE_DICTIONARY) or craft.is_empty():
		craft = {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": [], "has_power": true}
	if kitchen.has_method("_pakai_keadaan"):
		kitchen.call("_pakai_keadaan", craft)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	var kitchen_script = load("res://scene/level_3/build_system/kitchen_table/kitchen_table_actual.gd")
	if bahan_script != null and kitchen_script != null and kitchen_script.has_method("kos_bina_data"):
		var kos := []
		for d in kitchen_script.kos_bina_data():
			var ikon = null
			var ipath := str(d.get("ikon_path", ""))
			if ipath != "":
				ikon = load(ipath)
				ikon = ikon
				ikon = ikon
			kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0:
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), kitchen, -1)

func _main_kesan_kitchen_state(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var keadaan = data.get("keadaan", {})
	if typeof(keadaan) != TYPE_DICTIONARY:
		return
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		var neutral := s.is_in_group("PerabotNeutral")
		if not bool(s.get_meta("server_spawned", false)) and not neutral:
			continue
		if str(s.get("nama_stesen")) != "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		if s.has_method("_pakai_keadaan"):
			s.call("_pakai_keadaan", keadaan)

func _main_kesan_kitchen_hp(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var hp := int(data.get("hp", 2))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var hp_lama := int(s.get_meta("hp_serangan", hp))
		s.set_meta("hp_serangan", hp)
		if hp > hp_lama:
			_bunyi_baiki_siap(pos)
		var hpmax := int(s.get_meta("hp_sasaran_maks", hp))
		if hpmax < 1:
			hpmax = hp
		var bhp = load("res://scene/level_3/build_system/BarHpStruktur.gd")
		var ret = load("res://scene/level_3/build_system/KesanRetak.gd")
		if hp >= hpmax:
			if bhp != null:
				bhp.buang(s)
			if ret != null:
				ret.buang(s)
		else:
			if bhp != null and bhp.has_method("papar"):
				bhp.papar(s, hp, hpmax)
			var spr := s.get_node_or_null("Sprite2D") as Sprite2D
			var saiz_retak := Vector2(24.0, 24.0)
			if spr != null and spr.texture != null:
				saiz_retak = spr.texture.get_size() * spr.scale.abs()
			if ret != null and ret.has_method("papar"):
				ret.papar(s, saiz_retak, 1.0 - float(hp) / float(hpmax))
		return

func _main_kesan_kitchen_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if str(s.get("nama_stesen")) != "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var kc_script = load("res://scene/level_3/build_system/kitchen_table/kitchen_table_actual.gd")
			if bahan_script != null and kc_script != null and kc_script.has_method("kos_bina_data"):
				var kos := []
				for d in kc_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
						ikon = ikon
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _main_kesan_smelter_state(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var keadaan = data.get("keadaan", {})
	if typeof(keadaan) != TYPE_DICTIONARY:
		return
	for s in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if str(s.get("nama_stesen")) == "Kitchen":
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		if s.has_method("_pakai_keadaan"):
			s.call("_pakai_keadaan", keadaan)

func _main_kesan_smelter_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	# Buang rancangan smelter yang sepadan, jika ada.
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D):
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0:
			var lr := _laluan_rancangan(r)
			if lr.contains("Smelter"):
				r.queue_free()
	# Elak duplikasi (termasuk nod yang sedang queue_free).
	for sm in get_tree().get_nodes_in_group("Smelter"):
		if not is_instance_valid(sm) or not (sm is Node2D) or sm.is_queued_for_deletion():
			continue
		if not bool(sm.get_meta("server_spawned", false)):
			continue
		if str(sm.get("nama_stesen")) == "Kitchen":
			continue
		if (sm as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var smelter := scene.instantiate() as Node2D
	smelter.set_meta("server_spawned", true)
	induk.add_child(smelter)
	smelter.global_position = pos
	JADUAL.guna_putaran(smelter, int(data.get("rotasi", data.get("rot", 0))))
	var craft = data.get("craft", {})
	if not (typeof(craft) == TYPE_DICTIONARY) or craft.is_empty():
		craft = {"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0, "jumlah": 0, "unit_selesai": 0, "masa": 0.0, "hasil": [], "has_power": true}
	smelter.call("_pakai_keadaan", craft)
	var hp_val := int(data.get("hp", 2))
	smelter.set_meta("hp_serangan", hp_val)
	var hpmax := hp_val
	if hpmax < 1:
		hpmax = 2
	smelter.set_meta("hp_sasaran_maks", hpmax)
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)
	# Popup -1 untuk bahan (sama seperti singleplayer).
	var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
	if bahan_script != null:
		var kos := []
		var sm_script = load("res://scene/level_3/build_system/smelter/smelter_actual.gd")
		if sm_script != null and sm_script.has_method("kos_bina_data"):
			for d in sm_script.kos_bina_data():
				var ikon = null
				var ipath := str(d.get("ikon_path", ""))
				if ipath != "":
					ikon = load(ipath)
				kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
		if kos.size() > 0 and (str(data.get("email", "")) == "" or NetworkManager.email == str(data.get("email", ""))):
			bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), smelter, -1)


func _main_kesan_bee_hive_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0 and _laluan_rancangan(r).contains("BeeHive"):
			return
	var preview_scene := load("res://scene/level_3/build_system/BeeHive/BeeHive_Preview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	preview.set_meta("rotasi", int(data.get("rot", data.get("rotasi", 0))))
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_bee_hive_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if is_instance_valid(r) and r is Node2D and not r.is_queued_for_deletion() \
				and _laluan_rancangan(r).contains("BeeHive") \
				and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_bee_hive_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if is_instance_valid(r) and r is Node2D and not r.is_queued_for_deletion() \
				and _laluan_rancangan(r).contains("BeeHive") \
				and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()
	for s in get_tree().get_nodes_in_group("BeeHive"):
		if is_instance_valid(s) and s is Node2D and not s.is_queued_for_deletion() \
				and bool(s.get_meta("server_spawned", false)) \
				and (s as Node2D).global_position.distance_to(pos) <= 8.0:
			_pakai_tugasan_hive(s, data)
			return
	var scene := load("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var bh := scene.instantiate() as Node2D
	bh.set_meta("server_spawned", true)
	induk.add_child(bh)
	bh.global_position = pos
	JADUAL.guna_putaran(bh, int(data.get("rotasi", data.get("rot", 0))))
	_pakai_tugasan_hive(bh, data)
	var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
	if pg != null:
		pg.tanda_kotor_semua("bee_hive_bina_klien")
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)


func _pakai_tugasan_hive(h: Node, data: Dictionary) -> void:
	if h == null or not is_instance_valid(h) or not data.has("tugasan"):
		return
	if not h.has_method("pakai_data_simpanan_tambahan"):
		return
	var tugs = data.get("tugasan", {})
	if typeof(tugs) != TYPE_DICTIONARY:
		return
	h.call("pakai_data_simpanan_tambahan", {"bee_hive_tugasan": tugs})

func _main_kesan_bee_hive_tugas(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var koloni := str(data.get("koloni", ""))
	var indeks := int(data.get("indeks", -1))
	var tugas := str(data.get("tugas", ""))
	for s in get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		if s.has_method("set_tugasan_pekerja"):
			s.call("set_tugasan_pekerja", koloni, indeks, tugas)
		return

func _main_kesan_bee_hive_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_perabot(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var bh_script = load("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.gd")
			if bahan_script != null and bh_script != null and bh_script.has_method("kos_bina_data"):
				var kos := []
				for d in bh_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return

func _laluan_rancangan(r: Node) -> String:
	# RancanganPerabot (anak) tidak simpan laluan sebenar; ia ada pada preview (parent).
	var induk := r.get_parent() if r != null else null
	var v = null
	if induk != null:
		v = induk.get("fail_bangunan_sebenar_tscn")
	if v == null:
		v = r.get("fail_bangunan_sebenar_tscn") if r != null else null
	if v == null:
		return ""
	return str(v)

func _main_kesan_oxygen_diffuser_plan(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if not is_instance_valid(r) or not (r is Node2D) or r.is_queued_for_deletion():
			continue
		if (r as Node2D).global_position.distance_to(pos) <= 8.0 and _laluan_rancangan(r).contains("OxygenDiffuser"):
			return
	var preview_scene := load("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserPreview.tscn") as PackedScene
	if preview_scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var preview := preview_scene.instantiate() as Node2D
	induk.add_child(preview)
	preview.global_position = pos
	preview.set_meta("rotasi", int(data.get("rot", data.get("rotasi", 0))))
	var ok := false
	if preview.get("rancangan") != null:
		var rc = preview.get("rancangan")
		if rc != null and rc.has_method("mulakan"):
			ok = bool(rc.call("mulakan", false, false))
	if not ok:
		preview.queue_free()

func _main_kesan_oxygen_diffuser_plan_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if is_instance_valid(r) and r is Node2D and not r.is_queued_for_deletion() \
				and _laluan_rancangan(r).contains("OxygenDiffuser") \
				and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()

func _main_kesan_oxygen_diffuser_bina(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for r in get_tree().get_nodes_in_group("RancanganPerabotDiletak"):
		if is_instance_valid(r) and r is Node2D and not r.is_queued_for_deletion() \
				and _laluan_rancangan(r).contains("OxygenDiffuser") \
				and (r as Node2D).global_position.distance_to(pos) <= 8.0:
			r.queue_free()
	for s in get_tree().get_nodes_in_group("OxygenDiffuser"):
		if is_instance_valid(s) and s is Node2D and not s.is_queued_for_deletion() \
				and bool(s.get_meta("server_spawned", false)) \
				and (s as Node2D).global_position.distance_to(pos) <= 8.0:
			return
	var scene := load("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.tscn") as PackedScene
	if scene == null:
		return
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	var od := scene.instantiate() as Node2D
	od.set_meta("server_spawned", true)
	induk.add_child(od)
	od.global_position = pos
	JADUAL.guna_putaran(od, int(data.get("rotasi", data.get("rot", 0))))
	var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
	if pg != null:
		pg.daftar_diffuser(od)
		pg.tanda_kotor_semua("oxygen_diffuser_bina_klien")
	var sfx = get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("bina_siap", pos, -3.0)

func _main_kesan_oxygen_diffuser_hapus(data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rosak := bool(data.get("rosak", false))
	for s in get_tree().get_nodes_in_group("OxygenDiffuser"):
		if not is_instance_valid(s) or not (s is Node2D) or s.is_queued_for_deletion():
			continue
		if not bool(s.get_meta("server_spawned", false)):
			continue
		if (s as Node2D).global_position.distance_to(pos) > 8.0:
			continue
		var sfx = get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("mainkan_di"):
			sfx.mainkan_di("roboh_siap", pos, -3.0)
		var pg = load("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")
		if pg != null:
			pg.nyahdaftar_diffuser(s)
		if not rosak:
			var bahan_script = load("res://scene/level_3/build_system/BahanBinaan.gd")
			var od_script = load("res://scene/level_3/build_system/OxygenDiffuser/OxygenDiffuserActual.gd")
			if bahan_script != null and od_script != null and od_script.has_method("kos_bina_data"):
				var kos := []
				for d in od_script.kos_bina_data():
					var ikon = null
					var ipath := str(d.get("ikon_path", ""))
					if ipath != "":
						ikon = load(ipath)
					kos.append({"id": str(d.get("id", "")), "nama": str(d.get("nama", "")), "ikon": ikon, "diperlukan": int(d.get("jumlah", 0))})
				if kos.size() > 0:
					bahan_script.papar_iklan(kos, pos + Vector2(0.0, -10.0), s, 1)
		s.queue_free()
		return
