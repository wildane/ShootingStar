extends Node2D

## Biome lebah: dibina sepenuhnya dalam kod supaya mudah dialih dan dilaras.
## Biome ini ada TIGA koloni robot yang masing-masing ada sarang, PNG, warna,
## bunyi, bilangan lebah dan ratu sendiri:
##   Amber  - koloni asal, seimbang.
##   Nila   - pantas dan rapuh, dengung tinggi, banyak lebah kecil.
##   Magma  - berat dan tebal, dengung rendah, sengat kuat.
## Selain koloni, biome ada penghuni kecil (kumbang, capung, ngengat) dan
## sumber yang boleh dilombong (bijih asteroid, kristal tenaga, serpihan kapal).
##
## Respawn per koloni (bilangan lebah setiap koloni adalah tetap):
## - pekerja (lebah kecil) kembali selepas `masa_respawn_kecil` (1 minit),
## - pengawal dan ratu (lebah besar) selepas `masa_respawn_besar` (2 minit),
## - bila SEMUA lebah satu koloni mati, sarang koloni itu sunyi selama
##   `masa_respawn_semua` (5 minit) sebelum koloninya lahir semula.

const BUNGA_TEX: Texture2D = preload("res://scene/biome_lebah/bunga_nektar.png")
const KRISTAL_TEX: Texture2D = preload("res://scene/biome_lebah/kristal_madu.png")
const NEBULA_TEX: Texture2D = preload("res://scene/biome_lebah/nebula_lebah.png")

const SARANG_AMBER: PackedScene = preload("res://scene/biome_lebah/SarangLebah.tscn")
const SARANG_NILA: PackedScene = preload("res://scene/biome_lebah/SarangLebahNila.tscn")
const SARANG_MAGMA: PackedScene = preload("res://scene/biome_lebah/SarangLebahMagma.tscn")

const PEKERJA_AMBER: PackedScene = preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PENGAWAL_AMBER: PackedScene = preload("res://scene/Mob/Lebah/LebahPengawal.tscn")
const RATU_AMBER: PackedScene = preload("res://scene/Mob/Lebah/LebahRatu.tscn")

const PEKERJA_NILA: PackedScene = preload("res://scene/Mob/Lebah/LebahPekerjaNila.tscn")
const PENGAWAL_NILA: PackedScene = preload("res://scene/Mob/Lebah/LebahPengawalNila.tscn")
const RATU_NILA: PackedScene = preload("res://scene/Mob/Lebah/LebahRatuNila.tscn")

const PEKERJA_MAGMA: PackedScene = preload("res://scene/Mob/Lebah/LebahPekerjaMagma.tscn")
const PENGAWAL_MAGMA: PackedScene = preload("res://scene/Mob/Lebah/LebahPengawalMagma.tscn")
const RATU_MAGMA: PackedScene = preload("res://scene/Mob/Lebah/LebahRatuMagma.tscn")

const KUMBANG_TEX: Texture2D = preload("res://scene/biome_lebah/kumbang_robot.png")
const CAPUNG_TEX: Texture2D = preload("res://scene/biome_lebah/capung_robot.png")
const NGENGAT_TEX: Texture2D = preload("res://scene/biome_lebah/ngengat_robot.png")

const BIJIH_TEX: Texture2D = preload("res://scene/biome_lebah/bijih_asteroid.png")
const KRISTAL_TENAGA_TEX: Texture2D = preload("res://scene/biome_lebah/kristal_tenaga.png")
const SERPIHAN_TEX: Texture2D = preload("res://scene/biome_lebah/serpihan_kapal.png")

const BATU_LOMBONG: PackedScene = preload("res://scene/biome_lebah/BatuLombongBiome.tscn")

const SKRIP_KRITTER: Script = preload("res://scene/biome_lebah/CritterBiome.gd")

## Semua meteorit dalam jarak ini dari sarang dibuang dan diganti batu lombong.
const JARAK_SARANG_BERSIH: float = 420.0
## Jejari pejal batu lombong biome (poligon ~29.4 px) + 4 px ruang.
const JEJARI_BATU_PEJI: float = 34.0

@export_group("Saiz Biome")
@export var jejari_biome: float = 700.0
@export var jarak_bunga_min: float = 140.0
@export var jarak_bunga_maks: float = 520.0

@export_group("Isi Biome")
@export var jumlah_bunga: int = 16
@export var jumlah_kristal: int = 12
@export var jumlah_debu: int = 60
@export var jumlah_kumbang: int = 7
@export var jumlah_capung: int = 6
@export var jumlah_ngengat: int = 4
@export var jumlah_bijih: int = 3
@export var jumlah_kristal_tenaga: int = 3
@export var jumlah_serpihan: int = 2

@export_group("Respawn")
## Lebah kecil (pekerja) kembali selepas masa ini.
@export var masa_respawn_kecil: float = 60.0
## Lebah besar (pengawal, ratu) kembali selepas masa ini.
@export var masa_respawn_besar: float = 120.0
## Bila semua lebah satu koloni mati, sarang koloni itu sunyi selama ini.
@export var masa_respawn_semua: float = 300.0

@export_group("Benih")
@export var benih: int = 20261208

var rng := RandomNumberGenerator.new()
## Setiap koloni: sarang, skrip lebah, scene ratu, senarai slot dan timer.
var _koloni: Array[Dictionary] = []
var _pemain_mati: bool = false
var _nod_pemain: Node = null
var _hc_pemain: Node = null
## Titik isi biome yang sudah diduduki, supaya tiada yang bertindih.
var _terpakai: Array[Vector2] = []


## Klien multiplayer: biome hanya bina pemandangan dan sarang visual. Semua
## lebah, ratu dan bantuan adalah cermin server (snapshot musuh), jadi jangan
## spawn atau jalankan AI tempatan supaya tiada pendua.
func _klien_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server


func _ready() -> void:
	add_to_group("BiomeLebah")
	# Dunia multiplayer guna benih daripada server supaya semua objek biome sama.
	if (NetworkManager.aktif or NetworkManager.mod_server) and NetworkManager.seed_dunia != 0:
		rng.seed = NetworkManager.seed_dunia
	else:
		rng.seed = benih
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	_bina_nebula()
	_bina_koloni()
	_bersih_meteorit_dekat_sarang()
	_bina_batu_lombong()
	_bina_bunga()
	_bina_kristal()
	_bina_debu()
	_bina_kritter()
	_bina_sumber()
	_bina_kristal_lombong()
	var jumlah_lebah: int = 0
	for k in _koloni:
		jumlah_lebah += (k["slot"] as Array).size()
	print("[BiomeLebah] siap: ", jumlah_bunga, " bunga, ", _koloni.size(), " koloni, ",
			jumlah_lebah, " lebah")


func _process(delta: float) -> void:
	if _klien_mp():
		return
	_semak_pemain_mati()
	for ki in _koloni.size():
		_proses_koloni(ki, delta)


func _proses_koloni(ki: int, delta: float) -> void:
	var k: Dictionary = _koloni[ki]
	# Bantuan ratu bukan ahli slot, jadi kematiannya tidak memanggil
	# _on_lebah_mati; semak di sini supaya timer 5 minit tetap bermula.
	if not k["kosong"] and _semua_mati(ki):
		_mula_kosong(ki)
		return

	# Koloni musnah: kira detik sampai semua lebah koloni itu lahir semula.
	if k["kosong"]:
		k["masa_semua"] = maxf(float(k["masa_semua"]) - delta, 0.0)
		var sarang = k["sarang"]
		if _sah(sarang) and sarang.has_method("paparkan_pemasa"):
			sarang.paparkan_pemasa(k["masa_semua"])
		if k["masa_semua"] <= 0.0:
			_lahir_semula_koloni(ki)
		return

	var slot: Array = k["slot"]
	for i in slot.size():
		var data: Dictionary = slot[i]
		if data["hidup"]:
			continue
		data["baki"] = float(data["baki"]) - delta
		if data["baki"] <= 0.0:
			_lahir(ki, i)


# ---- pembinaan biome --------------------------------------------------

func _bina_nebula() -> void:
	var latar := Sprite2D.new()
	latar.name = "NebulaLebah"
	latar.texture = NEBULA_TEX
	latar.z_index = -20
	latar.modulate = Color(1.0, 0.95, 0.88, 0.72)
	latar.scale = Vector2(1.7, 1.7)
	# Tepi bergumpal seperti awan sudah dibakar dalam alfa PNG, jadi tiada
	# shader yang perlu kira bunyi setiap piksel setiap frame.
	add_child(latar)


## Tiga koloni, setiap satu di tempat sendiri dalam biome.
func _bina_koloni() -> void:
	var takrif: Array = [
		{
			"nama": "Amber",
			"sarang": SARANG_AMBER, "pekerja": PEKERJA_AMBER,
			"pengawal": PENGAWAL_AMBER, "ratu": RATU_AMBER,
			"pos": Vector2(0.0, -320.0), "pekerja_bil": 6, "pengawal_bil": 2,
		},
		{
			"nama": "Nila",
			"sarang": SARANG_NILA, "pekerja": PEKERJA_NILA,
			"pengawal": PENGAWAL_NILA, "ratu": RATU_NILA,
			"pos": Vector2(-440.0, 240.0), "pekerja_bil": 8, "pengawal_bil": 3,
		},
		{
			"nama": "Magma",
			"sarang": SARANG_MAGMA, "pekerja": PEKERJA_MAGMA,
			"pengawal": PENGAWAL_MAGMA, "ratu": RATU_MAGMA,
			"pos": Vector2(440.0, 240.0), "pekerja_bil": 5, "pengawal_bil": 2,
		},
	]
	for t in takrif:
		var sarang: Node2D = (t["sarang"] as PackedScene).instantiate()
		add_child(sarang)
		sarang.global_position = global_position + (t["pos"] as Vector2)
		_terpakai.append(sarang.global_position)
		_koloni.append({
			"sarang": sarang,
			"nama": t["nama"],
			"pekerja": t["pekerja"],
			"pengawal": t["pengawal"],
			"ratu": t["ratu"],
			"slot": [],
			"kosong": false,
			"masa_semua": 0.0,
		})
		var ki: int = _koloni.size() - 1
		if not _klien_mp():
			_bina_lebah(ki, t["pekerja"], int(t["pekerja_bil"]), false)
			_bina_lebah(ki, t["pengawal"], int(t["pengawal_bil"]), true)


func _bina_lebah(ki: int, scene: PackedScene, bilangan: int, besar: bool) -> void:
	var slot: Array = _koloni[ki]["slot"]
	var pusat: Vector2 = (_koloni[ki]["sarang"] as Node2D).global_position
	var jejari_lebah: float = JenisMob.jejari_kolider_scene(scene)
	for i in bilangan:
		# Pekerja mula bertaburan jauh di seluruh biome. Pengawal kekal
		# dekat sarang kerana tugasnya menjaga.
		var jarak_min: float = 40.0 if besar else 150.0
		var jarak_maks: float = 150.0 if besar else jejari_biome * 0.9
		var posisi: Vector2 = _cari_posisi_lebah(pusat, jarak_min, jarak_maks, jejari_lebah)
		if not posisi.is_finite():
			continue
		slot.append({
			"scene": scene,
			"besar": besar,
			"hidup": true,
			"baki": 0.0,
			"posisi": posisi,
		})
		_lahir(ki, slot.size() - 1)


## Meteorit yang berlegar dekat sarang dibuang: spawnernya dipadam dan
## meteorit sedia ada di situ dibuang, supaya kawasan sarang bersih.
func _bersih_meteorit_dekat_sarang() -> void:
	var dibuang: int = 0
	var akar := get_tree().current_scene
	if akar != null:
		for nod in akar.find_children("*", "", true, false):
			if not nod is Node2D:
				continue
			if not nod.has_method("spawn_meteorite_at_position"):
				continue
			if _dekat_sarang((nod as Node2D).global_position):
				nod.queue_free()
				dibuang += 1
	for m in get_tree().get_nodes_in_group("Meteorit"):
		if not is_instance_valid(m) or not m is Node2D:
			continue
		if _dekat_sarang((m as Node2D).global_position):
			m.queue_free()
			dibuang += 1
	if dibuang > 0:
		print("[BiomeLebah] ", dibuang, " meteorit dekat sarang dibuang")


func _dekat_sarang(posisi: Vector2) -> bool:
	for k in _koloni:
		var sarang = k["sarang"]
		if _sah(sarang) and posisi.distance_to((sarang as Node2D).global_position) < JARAK_SARANG_BERSIH:
			return true
	return false


## Satu batu lombong dekat setiap sarang (ganti meteorit yang dibuang).
## Batu ini tiada item jatuh, tetapi cara melombongnya sama.
func _bina_batu_lombong() -> void:
	for k in _koloni:
		var sarang = k["sarang"]
		if not _sah(sarang):
			continue
		var pusat: Vector2 = (sarang as Node2D).global_position
		var titik: Vector2 = Vector2.INF
		# Pastikan batu tidak bertindih dengan sarang, isi lain atau benda pejal.
		for cubaan in 60:
			var calon: Vector2 = pusat + _arah_rawak() * rng.randf_range(150.0, 210.0)
			if _dekat_titik(calon, 120.0) or _titik_pejal(calon, JEJARI_BATU_PEJI):
				continue
			titik = calon
			break
		if not titik.is_finite():
			for cubaan in 120:
				var calon2: Vector2 = pusat + _arah_rawak() * rng.randf_range(150.0, 210.0)
				if not _titik_pejal(calon2, JEJARI_BATU_PEJI):
					titik = calon2
					break
		if not titik.is_finite():
			continue
		var batu: Area2D = BATU_LOMBONG.instantiate()
		batu.name = "BatuLombong" + String(k["nama"])
		add_child(batu)
		batu.global_position = titik
		_terpakai.append(titik)


func _arah_rawak() -> Vector2:
	var sudut := rng.randf() * TAU
	return Vector2(cos(sudut), sin(sudut))


func _dekat_titik(titik: Vector2, jarak: float) -> bool:
	for lain in _terpakai:
		if titik.distance_to(lain) < jarak:
			return true
	return false


func _bina_bunga() -> void:
	for i in jumlah_bunga:
		var bunga := Sprite2D.new()
		bunga.name = "BungaNektar%d" % (i + 1)
		bunga.texture = BUNGA_TEX
		bunga.scale = Vector2.ONE * rng.randf_range(0.15, 0.22)
		bunga.z_index = -2
		bunga.rotation = rng.randf() * TAU
		add_child(bunga)
		bunga.global_position = _posisi_bebas(jarak_bunga_min, jarak_bunga_maks, 95.0)
		bunga.add_to_group("BungaNektar")

		# Bunga bergoyang perlahan dan berdenyut cahaya.
		var asas: float = bunga.rotation
		var goyang := create_tween().set_loops()
		goyang.tween_property(bunga, "rotation", asas + 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas - 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		var cahaya := create_tween().set_loops()
		cahaya.tween_property(bunga, "modulate", Color(1.14, 1.1, 1.0, 1.0), rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)
		cahaya.tween_property(bunga, "modulate", Color.WHITE, rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)


func _bina_kristal() -> void:
	for i in jumlah_kristal:
		var kristal := Sprite2D.new()
		kristal.name = "KristalMadu%d" % (i + 1)
		kristal.texture = KRISTAL_TEX
		kristal.scale = Vector2.ONE * rng.randf_range(0.12, 0.20)
		kristal.z_index = -3
		kristal.rotation = rng.randf() * TAU
		kristal.modulate = Color(1.0, 0.95, 0.82, 0.95)
		add_child(kristal)
		kristal.global_position = _posisi_bebas(90.0, jejari_biome * 0.95, 85.0)
		kristal.add_to_group("KristalMadu")


func _bina_debu() -> void:
	var debu := CPUParticles2D.new()
	debu.name = "DebuMadu"
	debu.z_index = -4
	debu.amount = jumlah_debu
	debu.lifetime = 7.0
	debu.preprocess = 3.0
	debu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	debu.emission_sphere_radius = jejari_biome * 0.85
	debu.direction = Vector2(0, -1)
	debu.spread = 180.0
	debu.gravity = Vector2.ZERO
	debu.initial_velocity_min = 2.0
	debu.initial_velocity_max = 10.0
	debu.scale_amount_min = 0.5
	debu.scale_amount_max = 1.6
	debu.color = Color(1.0, 0.82, 0.42, 0.55)
	add_child(debu)
	debu.emitting = true


## Penghuni kecil: robot kumbang, capung dan ngengat yang terbang bebas.
func _bina_kritter() -> void:
	var jenis: Array = [
		{"tex": KUMBANG_TEX, "nama": "Kumbang", "bil": jumlah_kumbang,
			"skala": Vector2(0.07, 0.11), "laju": Vector2(12.0, 24.0),
			"bunyi": "kumbang", "sela": Vector2(5.0, 9.0), "warna": Color(1.0, 1.0, 1.0)},
		{"tex": CAPUNG_TEX, "nama": "Capung", "bil": jumlah_capung,
			"skala": Vector2(0.08, 0.12), "laju": Vector2(46.0, 80.0),
			"bunyi": "capung", "sela": Vector2(3.0, 6.0), "warna": Color(1.0, 1.0, 1.0)},
		{"tex": NGENGAT_TEX, "nama": "Ngengat", "bil": jumlah_ngengat,
			"skala": Vector2(0.06, 0.1), "laju": Vector2(16.0, 30.0),
			"bunyi": "ngengat", "sela": Vector2(7.0, 12.0), "warna": Color(0.95, 0.92, 1.0)},
	]
	for j in jenis:
		for i in int(j["bil"]):
			var kritter: Node2D = SKRIP_KRITTER.new()
			kritter.name = "%s%d" % [j["nama"], i + 1]
			kritter.set("tekstur", j["tex"])
			kritter.set("skala", rng.randf_range((j["skala"] as Vector2).x, (j["skala"] as Vector2).y))
			kritter.set("kelajuan", rng.randf_range((j["laju"] as Vector2).x, (j["laju"] as Vector2).y))
			kritter.set("warna", j["warna"])
			kritter.set("bunyi", j["bunyi"])
			kritter.set("sela_bunyi", rng.randf_range((j["sela"] as Vector2).x, (j["sela"] as Vector2).y))
			# Jarak jelajah lebih luas supaya kritter bergerak, bukan setompok.
			kritter.set("jarak_roam", rng.randf_range(150.0, 260.0))
			add_child(kritter)
			kritter.global_position = _posisi_bebas(240.0, jejari_biome * 0.95, 190.0)


## Sumber biome dilombong macam batu lombong: ketukan berulang, tiada item.
func _bina_sumber() -> void:
	var jenis: Array = [
		{"tex": BIJIH_TEX, "nama": "BijihAsteroid", "bil": jumlah_bijih,
			"skala": Vector2(0.11, 0.16)},
		{"tex": SERPIHAN_TEX, "nama": "SerpihanKapal", "bil": jumlah_serpihan,
			"skala": Vector2(0.10, 0.15)},
	]
	for j in jenis:
		for i in int(j["bil"]):
			var titik: Vector2 = _posisi_bebas(180.0, jejari_biome * 0.92, 150.0, JEJARI_BATU_PEJI)
			if not titik.is_finite():
				continue
			var sumber: Area2D = BATU_LOMBONG.instantiate()
			sumber.name = "%s%d" % [j["nama"], i + 1]
			sumber.set("tekstur", j["tex"])
			sumber.set("skala", rng.randf_range((j["skala"] as Vector2).x, (j["skala"] as Vector2).y))
			sumber.rotation = rng.randf() * TAU
			add_child(sumber)
			sumber.global_position = titik


## Titik pejal/zon larangan atau terlalu dekat mob lain.
func _titik_pejal(titik: Vector2, jejari: float) -> bool:
	var dunia := get_world_2d() if is_inside_tree() else null
	if JenisMob.bertindih_benda_pejal(dunia, titik, jejari):
		return true
	if ZonBinaan.bulatan_kena_zon(dunia, titik, jejari):
		return true
	return JenisMob.terlalu_dekat_mob_lain(get_tree() if is_inside_tree() else null, titik, jejari)

func _cari_posisi_lebah(pusat: Vector2, jarak_min: float, jarak_maks: float, jejari: float) -> Vector2:
	for _cubaan in range(60):
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(jarak_min, maxf(jarak_min, jarak_maks))
		var calon: Vector2 = pusat + Vector2(cos(sudut), sin(sudut)) * jarak
		if _titik_pejal(calon, jejari):
			continue
		return calon
	return Vector2.INF

## Cari tempat kosong dalam biome supaya isi tidak bertindih.
## `jarak_min`/`jarak_maks` ialah jarak dari pusat biome, `jarak_gap` jarak
## minimum antara satu isi dengan isi lain. Jika `jejari_pejal` > 0, calon juga
## mesti bebas daripada benda pejal/zon/mob dan tiada spawn paksa bila penuh.
func _posisi_bebas(jarak_min: float, jarak_maks: float, jarak_gap: float,
		jejari_pejal: float = 0.0) -> Vector2:
	for cubaan in 60:
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(jarak_min, jarak_maks)
		var titik: Vector2 = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		var bebas: bool = true
		for lain in _terpakai:
			if titik.distance_to(lain) < jarak_gap:
				bebas = false
				break
		if bebas and jejari_pejal > 0.0 and _titik_pejal(titik, jejari_pejal):
			bebas = false
		if bebas:
			_terpakai.append(titik)
			return titik
	if jejari_pejal > 0.0:
		# Cuba lagi tanpa jarak hiasan, tetapi masih elak benda pejal/zon/mob.
		for _cubaan in range(120):
			var sudut2 := rng.randf() * TAU
			var jarak2 := rng.randf_range(jarak_min, jarak_maks)
			var titik2: Vector2 = global_position + Vector2(cos(sudut2), sin(sudut2)) * jarak2
			if _titik_pejal(titik2, jejari_pejal):
				continue
			_terpakai.append(titik2)
			return titik2
		return Vector2.INF
	# Biome sudah penuh: guna tempat terakhir sahaja daripada bertindih teruk.
	var guna: Vector2 = global_position + Vector2(cos(rng.randf() * TAU), sin(rng.randf() * TAU)) * jarak_maks
	_terpakai.append(guna)
	return guna


## Kristal tenaga dilombong macam batu lombong: ketukan berulang, tiada item.
## Kristal ini tiada tapak, jadi ia boleh berpusing penuh tanpa nampak terbalik.
func _bina_kristal_lombong() -> void:
	for i in jumlah_kristal_tenaga:
		var titik: Vector2 = _posisi_bebas(160.0, jejari_biome * 0.92, 150.0, JEJARI_BATU_PEJI)
		if not titik.is_finite():
			continue
		var kristal: Area2D = BATU_LOMBONG.instantiate()
		kristal.name = "KristalTenaga%d" % (i + 1)
		kristal.set("tekstur", KRISTAL_TENAGA_TEX)
		kristal.set("skala", rng.randf_range(0.12, 0.15))
		kristal.set("hp_maks", 5)
		# Kristal tiada tapak, jadi putaran penuh 360 darjah nampak betul.
		kristal.rotation = rng.randf() * TAU
		add_child(kristal)
		kristal.global_position = titik


# ---- respawn per koloni ----------------------------------------------

## Lahirkan lebah bagi satu slot.
func _lahir(ki: int, indeks: int) -> void:
	var slot: Array = _koloni[ki]["slot"]
	if indeks < 0 or indeks >= slot.size():
		return
	var data: Dictionary = slot[indeks]
	var adegan: PackedScene = data["scene"]
	var lebah = adegan.instantiate()
	add_child(lebah)
	lebah.global_position = data["posisi"]
	data["hidup"] = true
	data["baki"] = 0.0
	if lebah.has_signal("mati"):
		lebah.mati.connect(_on_lebah_mati.bind(ki, indeks))


## Ratu yang keluar dari sarang juga dikira ahli koloni supaya kematiannya
## ada respawn sendiri dan diambil kira dalam kiraan "semua mati".
func daftar_ratu(ratu: Node2D) -> void:
	if ratu == null:
		return
	var ki: int = _koloni_ratu(ratu)
	if ki < 0:
		return
	var slot: Array = _koloni[ki]["slot"]
	var indeks: int = slot.size()
	slot.append({
		"scene": _koloni[ki]["ratu"],
		"besar": true,
		"hidup": true,
		"baki": 0.0,
		"posisi": ratu.global_position,
	})
	if ratu.has_signal("mati"):
		ratu.mati.connect(_on_lebah_mati.bind(ki, indeks))


## Cari koloni bagi seekor ratu: ikut sarangnya, atau sarang terdekat.
func _koloni_ratu(ratu: Node2D) -> int:
	if "sarang" in ratu and ratu.sarang != null:
		for ki in _koloni.size():
			if _koloni[ki]["sarang"] == ratu.sarang:
				return ki
	var terbaik: int = -1
	var jarak_terbaik: float = INF
	for ki in _koloni.size():
		var sarang = _koloni[ki]["sarang"]
		if not _sah(sarang):
			continue
		var j: float = ratu.global_position.distance_to((sarang as Node2D).global_position)
		if j < jarak_terbaik:
			jarak_terbaik = j
			terbaik = ki
	return terbaik


func _on_lebah_mati(ki: int, indeks: int) -> void:
	if ki < 0 or ki >= _koloni.size():
		return
	var slot: Array = _koloni[ki]["slot"]
	if indeks < 0 or indeks >= slot.size():
		return
	var data: Dictionary = slot[indeks]
	if not data["hidup"]:
		return
	data["hidup"] = false
	data["baki"] = masa_respawn_besar if data["besar"] else masa_respawn_kecil
	if _semua_mati(ki):
		_mula_kosong(ki)


func _semua_mati(ki: int) -> bool:
	var k: Dictionary = _koloni[ki]
	var slot: Array = k["slot"]
	for data in slot:
		if data["hidup"]:
			return false
	# Bantuan ratu bukan ahli slot; selagi ada lebah koloni ini hidup,
	# koloni belum musnah. Lebah koloni lain tidak dikira.
	var sarang = k["sarang"]
	for l in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(l) and not l.is_dying and l.sarang == sarang:
			return false
	return slot.size() > 0


func _mula_kosong(ki: int) -> void:
	var k: Dictionary = _koloni[ki]
	if k["kosong"]:
		return
	k["kosong"] = true
	k["masa_semua"] = masa_respawn_semua
	# Tiada siapa tinggal untuk menyerang; sarang pasif supaya pemain boleh
	# menghampiri dan menunggu detik respawn.
	var sarang = k["sarang"]
	if _sah(sarang) and sarang.has_method("set_pasif"):
		sarang.set_pasif(true)
	if _sah(sarang):
		Sfx.mainkan_di(sarang.bunyi_amaran, (sarang as Node2D).global_position, -14.0, 0.7)
	print("[BiomeLebah] koloni ", k["nama"], " musnah; sarang sunyi ",
			masa_respawn_semua, "s")


func _lahir_semula_koloni(ki: int) -> void:
	var k: Dictionary = _koloni[ki]
	k["kosong"] = false
	k["masa_semua"] = 0.0
	var slot: Array = k["slot"]
	var sarang = k["sarang"]
	for i in slot.size():
		if not slot[i]["hidup"]:
			_lahir(ki, i)
	# Kitaran baru: sarang melahirkan ratu dengan HP penuh di sarangnya.
	if not _ada_slot_ratu(ki):
		var posisi: Vector2 = (sarang as Node2D).global_position if _sah(sarang) else global_position
		slot.append({
			"scene": k["ratu"],
			"besar": true,
			"hidup": false,
			"baki": 0.0,
			"posisi": posisi,
		})
		_lahir(ki, slot.size() - 1)
	if _sah(sarang):
		if sarang.has_method("set_pasif"):
			sarang.set_pasif(false)
		if sarang.has_method("tenang"):
			sarang.tenang()
		if "ratu_keluar" in sarang:
			sarang.ratu_keluar = true
	print("[BiomeLebah] koloni ", k["nama"], " lahir semula: ", _bilangan_koloni(ki), " lebah")


func _ada_slot_ratu(ki: int) -> bool:
	var ratu: PackedScene = _koloni[ki]["ratu"]
	for data in _koloni[ki]["slot"]:
		if data["scene"] == ratu:
			return true
	return false


## Pemain mati: kitaran respawn ratu setiap koloni bermula semula.
## Lebah TIDAK dipaksa pulang; pekerja dan pengawal terus buat kerja biasa.
func _semak_pemain_mati() -> void:
	if not is_instance_valid(_nod_pemain) or not _nod_pemain.is_in_group("Player"):
		_nod_pemain = get_tree().get_first_node_in_group("Player")
		_hc_pemain = null
	var pemain := _nod_pemain
	var mati: bool = false
	if is_instance_valid(pemain):
		if _hc_pemain == null or not is_instance_valid(_hc_pemain) or _hc_pemain.get_parent() != pemain:
			_hc_pemain = pemain.get_node_or_null("HealthComponent")
		var hc: Node = _hc_pemain
		if hc != null and ("is_dead" in hc):
			mati = bool(hc.is_dead)
	if mati and not _pemain_mati:
		_pemain_mati = true
		_pulangkan_koloni()
	elif not mati and _pemain_mati:
		_pemain_mati = false


## Pemain mati: semua lebah berhenti menyerang dan pulang ke sarang, bantuan
## ratu dibuang, dan sarang tenang semula. Jadi tiada lebah marah yang menunggu
## pemain di tempat respawn. Kitaran respawn ratu setiap koloni juga bermula semula.
func _pulangkan_koloni() -> void:
	var lebah_tenang: int = 0
	for l in get_tree().get_nodes_in_group("Lebah"):
		if not is_instance_valid(l) or not (l is Lebah) or (l as Lebah).is_dying:
			continue
		(l as Lebah).tenang_dan_pulang()
		lebah_tenang += 1
	# Gerombolan bantuan ratu hanya wujud untuk menyerang; buang semuanya supaya
	# tiada penyerang tinggal di sekitar tempat respawn.
	var bantuan_dibuang: int = 0
	for b in get_tree().get_nodes_in_group("BantuanRatu"):
		if is_instance_valid(b):
			b.queue_free()
			bantuan_dibuang += 1
	for ki in _koloni.size():
		var k: Dictionary = _koloni[ki]
		var sarang = k["sarang"]
		if _sah(sarang) and sarang.has_method("tenang"):
			sarang.tenang()
		var ratu: PackedScene = k["ratu"]
		for data in k["slot"]:
			if data["hidup"]:
				continue
			if data["scene"] == ratu:
				data["baki"] = masa_respawn_besar
	print("[BiomeLebah] pemain mati: ", lebah_tenang, " lebah tenang dan pulang, ",
			bantuan_dibuang, " bantuan dibuang, kitaran ratu bermula semula")


func bilangan_hidup() -> int:
	var bil: int = 0
	for ki in _koloni.size():
		bil += _bilangan_koloni(ki)
	return bil


# ---- simpan / muat server (multiplayer) --------------------------------
# Singleplayer tidak memanggil kaedah ini; SaveManager simpan state sendiri.
# Server guna snapshot yang sama supaya madu, kemarahan, ratu, sarang habis,
# timer respawn dan slot lebah (hidup/mati) pulih selepas server mula semula.
func data_simpan_server() -> Dictionary:
	var koloni: Array = []
	for k in _koloni:
		var sarang = k.get("sarang")
		if not _sah(sarang):
			continue
		var ratu_scene: PackedScene = k.get("ratu")
		var slot_simpan: Array = []
		for data in k.get("slot", []):
			if typeof(data) != TYPE_DICTIONARY:
				continue
			var jenis := "pekerja"
			if data.get("scene") == ratu_scene:
				jenis = "ratu"
			elif bool(data.get("besar", false)):
				jenis = "pengawal"
			var pos: Vector2 = data.get("posisi", Vector2.ZERO)
			slot_simpan.append({
				"jenis": jenis,
				"hidup": bool(data.get("hidup", false)),
				"baki": maxf(float(data.get("baki", 0.0)), 0.0),
				"x": pos.x,
				"y": pos.y,
			})
		koloni.append({
			"nama": str(k.get("nama", "")),
			"kosong": bool(k.get("kosong", false)),
			"masa_semua": maxf(float(k.get("masa_semua", 0.0)), 0.0),
			"madu": int(sarang.get("madu")),
			"marah": maxf(float(sarang.get("marah")), 0.0),
			"ratu_keluar": bool(sarang.get("ratu_keluar")),
			"habis": bool(sarang.get("habis")),
			"pasif": bool(sarang.get("pasif")),
			"masa_respawn": maxf(float(sarang.get("masa_respawn")), 0.0),
			"slot": slot_simpan,
		})
	return {"koloni": koloni}


func pakai_data_simpan_server(data: Dictionary) -> void:
	if _klien_mp():
		return
	var senarai = data.get("koloni", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	# Buang semua lebah binaan awal sekali sahaja sebelum pulihkan slot simpanan.
	# Nod lama mesti dikeluarkan serta-merta dari pokok supaya snapshot tidak
	# mengira lebah pendua semasa bingkai muat ini.
	var ada_slot := false
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and typeof(e.get("slot", null)) == TYPE_ARRAY \
				and not (e.get("slot", []) as Array).is_empty():
			ada_slot = true
			break
	if ada_slot and is_inside_tree():
		for l in get_tree().get_nodes_in_group("Lebah"):
			if not is_instance_valid(l) or not is_ancestor_of(l):
				continue
			var ibu_l = l.get_parent()
			if ibu_l != null:
				ibu_l.remove_child(l)
			# free() serta-merta membatalkan call_deferred(_cari_sarang) lebah
			# binaan awal supaya tiada ralat get_tree() semasa muat simpanan.
			l.free()
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var nama := str(e.get("nama", ""))
		var ki := -1
		for i in _koloni.size():
			if str(_koloni[i].get("nama", "")) == nama:
				ki = i
				break
		if ki < 0:
			continue
		var k: Dictionary = _koloni[ki]
		var sarang = k.get("sarang")
		if not _sah(sarang):
			continue
		var slot_mentah = e.get("slot", [])
		if typeof(slot_mentah) == TYPE_ARRAY and not (slot_mentah as Array).is_empty():
			var slot_baru: Array = []
			for s in slot_mentah:
				if typeof(s) != TYPE_DICTIONARY:
					continue
				var jenis := str(s.get("jenis", "pekerja"))
				var scene: PackedScene = null
				var besar := false
				if jenis == "ratu":
					scene = k.get("ratu")
					besar = true
				elif jenis == "pengawal":
					scene = k.get("pengawal")
					besar = true
				else:
					jenis = "pekerja"
					scene = k.get("pekerja")
				if scene == null:
					continue
				slot_baru.append({
					"scene": scene,
					"besar": besar,
					"hidup": bool(s.get("hidup", false)),
					"baki": maxf(float(s.get("baki", 0.0)), 0.0),
					"posisi": Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))),
				})
			if not slot_baru.is_empty():
				k["slot"] = slot_baru
				for i in slot_baru.size():
					if bool(slot_baru[i]["hidup"]):
						_lahir(ki, i)
		k["kosong"] = bool(e.get("kosong", false))
		k["masa_semua"] = maxf(float(e.get("masa_semua", 0.0)), 0.0)
		var madu_maks := int(sarang.get("madu_maks"))
		if madu_maks <= 0:
			madu_maks = 14
		sarang.set("madu", clampi(int(e.get("madu", 0)), 0, madu_maks))
		sarang.set("habis", bool(e.get("habis", false)))
		sarang.set("ratu_keluar", bool(e.get("ratu_keluar", false)))
		sarang.set("pasif", bool(e.get("pasif", false)))
		sarang.set("marah", maxf(float(e.get("marah", 0.0)), 0.0))
		if sarang.get("sprite") != null and bool(sarang.get("habis")):
			(sarang.get("sprite") as CanvasItem).modulate = Color(0.62, 0.56, 0.5, 1.0)
		if sarang.has_method("paparkan_pemasa"):
			sarang.call("paparkan_pemasa", maxf(float(e.get("masa_respawn", 0.0)), 0.0))


func _bilangan_koloni(ki: int) -> int:
	var bil: int = 0
	for data in _koloni[ki]["slot"]:
		if data["hidup"]:
			bil += 1
	return bil


func _sah(nod) -> bool:
	return nod != null and is_instance_valid(nod) and (nod as Node).is_inside_tree()
