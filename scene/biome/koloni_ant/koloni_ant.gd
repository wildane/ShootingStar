extends Asteroid

## Biome Koloni Ant (Part 2): planet/pulau terapung.
## Guna semula logik Asteroid sedia ada (bentuk poligon, dalam_asteroid dan
## tukar state BaseState/AngkasaState). Bentuk tanah ialah poligon tak seragam
## dengan tepi bergerigi, bukan petak. Semut dan hiasan kekal dalam pulau.
## Belum ada serangan, HP atau drop.

@export var saiz_biome: float = 3000.0
@export var jejari_jalan: float = 150.0

@export_group("Sarang Semut")
@export var max_worker: int = 6
@export var max_soldier: int = 2
@export var masa_respawn_semut: float = 5.0
@export var jejari_spawn_semut: float = 90.0

const SEMUT_WORKER := preload("res://scene/biome/koloni_ant/semut_worker.tscn")
const SEMUT_SOLDIER := preload("res://scene/biome/koloni_ant/semut_soldier.tscn")
const HIASAN_AKAR := preload("res://assets/koloni_ant/hiasan_akar.png")
const HIASAN_BATU := preload("res://assets/koloni_ant/hiasan_batu.png")
const HIASAN_KULAT := preload("res://assets/koloni_ant/hiasan_kulat.png")
const TELUR_SEMUT := preload("res://assets/koloni_ant/telur_semut.png")
const GRID_NAVIGASI := preload("res://scene/biome/koloni_ant/grid_navigasi.gd")
const BENIH_HIASAN: int = 20261222
## Grid tetap hiasan: 96px (saiz sprite maksimum ~86px, jadi hiasan bersebelahan
## tak bertindih). Telur pula snap pada grid yang sama dekat sarang.
const JARAK_GRID_HIASAN: float = 96.0
const JARAK_HIASAN_DARI_PUSAT: float = 420.0
const JARAK_TEPI_HIASAN: float = 96.0
const JEJARI_ART_AKAR: float = 119.0
const JEJARI_ART_BATU: float = 92.0
const JEJARI_ART_KULAT: float = 96.0
const JEJARI_ART_TELUR: float = 86.0
const JEJARI_HALANGAN_SARANG: float = 58.0
const JEJARI_HALANGAN_PINTU: float = 34.0
const SEL_TELUR: Array[Vector2i] = [
	Vector2i(-2, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-1, -1),
]

## Ambient pulau: gelung WAV 6 saat, volume rendah bawah bunyi semut (-22 dB)
## dan SFX lain. Main penuh dalam pulau, pudar hingga senyap bila jauh.
const BUNYI_AMBIENT := "res://assets/koloni_ant/bunyi/ambient_koloni_ant.wav"
const ISIPADU_AMBIENT_DB: float = -26.0
const ISIPADU_AMBIENT_SENYAP_DB: float = -60.0
const JARAK_AMBIENT_PENUH: float = 1600.0
const JARAK_AMBIENT_HILANG: float = 2400.0
const MASA_PUDAR_AMBIENT: float = 1.2

var _posisi_hiasan: Array = []
var _ambient_pemain: AudioStreamPlayer = null
var _isipadu_ambient: float = 0.0

var _semut_worker_hidup: int = 0
var _semut_soldier_hidup: int = 0
var _menunggu_semut: Array = []
var _rng_semut := RandomNumberGenerator.new()
var _kira_lahir_semut: int = 0
var _masa_semut_berjalan: bool = false


func _ready() -> void:
	add_to_group("BiomeKoloniAnt")
	_permukaan = get_node_or_null("Tanah") as Polygon2D
	_tepi = get_node_or_null("Tepi") as Line2D
	_tepi_glow = get_node_or_null("TepiGlow") as Line2D
	_bina_bentuk()
	_kemas_hiasan()
	_bina_hiasan()
	_bina_telur()
	_bina_grid_navigasi()
	_bina_ambient()
	_mula_koloni_semut()


func _klien_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server


func _mula_koloni_semut() -> void:
	if _klien_mp():
		return
	_masa_semut_berjalan = true
	_rng_semut.seed = 20261221 if NetworkManager.seed_dunia == 0 else NetworkManager.seed_dunia
	for i in range(maxi(max_worker, 0)):
		_lahir_semut("worker")
	for i in range(maxi(max_soldier, 0)):
		_lahir_semut("soldier")


func _posisi_lahir_semut(jenis: String = "worker") -> Vector2:
	if _poligon_dalam.size() < 3:
		return Vector2.INF
	var adegan: PackedScene = SEMUT_WORKER if jenis == "worker" else SEMUT_SOLDIER
	var jejari: float = JenisMob.jejari_kolider_scene(adegan)
	var dunia := get_world_2d() if is_inside_tree() else null
	for _cuba in range(60):
		var sudut: float = _rng_semut.randf() * TAU
		var jarak: float = _rng_semut.randf_range(24.0, maxf(jejari_spawn_semut, 24.0))
		var calon := Vector2(cos(sudut), sin(sudut)) * jarak
		if not Geometry2D.is_point_in_polygon(calon, _poligon_dalam):
			continue
		var titik_dunia := to_global(calon)
		if JenisMob.bertindih_benda_pejal(dunia, titik_dunia, jejari):
			continue
		if ZonBinaan.bulatan_kena_zon(dunia, titik_dunia, jejari):
			continue
		if JenisMob.terlalu_dekat_mob_lain(get_tree() if is_inside_tree() else null, titik_dunia, jejari):
			continue
		return calon
	return Vector2.INF


func _lahir_semut(jenis: String) -> Node2D:
	if not _masa_semut_berjalan or not is_inside_tree():
		return null
	if jenis == "worker" and _semut_worker_hidup >= max_worker:
		return null
	if jenis == "soldier" and _semut_soldier_hidup >= max_soldier:
		return null
	var posisi: Vector2 = _posisi_lahir_semut(jenis)
	if not posisi.is_finite():
		return null
	var adegan: PackedScene = SEMUT_WORKER if jenis == "worker" else SEMUT_SOLDIER
	var semut := adegan.instantiate() as Node2D
	if semut == null:
		return null
	_kira_lahir_semut += 1
	semut.name = ("SemutWorker%d" if jenis == "worker" else "SemutSoldier%d") % _kira_lahir_semut
	semut.set("benih", _kira_lahir_semut * 17 + (11 if jenis == "worker" else 101))
	semut.position = posisi
	add_child(semut)
	if semut.has_signal("semut_mati"):
		semut.connect("semut_mati", Callable(self, "_on_semut_mati"))
	if jenis == "worker":
		_semut_worker_hidup += 1
	else:
		_semut_soldier_hidup += 1
	return semut


func _on_semut_mati(semut: Node) -> void:
	if not is_instance_valid(semut):
		return
	var jenis := str(semut.get("jenis_semut"))
	if jenis == "worker":
		_semut_worker_hidup = maxi(0, _semut_worker_hidup - 1)
	else:
		_semut_soldier_hidup = maxi(0, _semut_soldier_hidup - 1)
	_menunggu_semut.append({"jenis": jenis, "baki": masa_respawn_semut})


func _process(delta: float) -> void:
	_proses_ambient(delta)
	if not _masa_semut_berjalan or _klien_mp():
		return
	var i := _menunggu_semut.size() - 1
	while i >= 0:
		var e: Dictionary = _menunggu_semut[i]
		e["baki"] = float(e.get("baki", 0.0)) - delta
		if float(e["baki"]) <= 0.0:
			var jenis := str(e.get("jenis", "worker"))
			_menunggu_semut.remove_at(i)
			if _lahir_semut(jenis) == null:
				_menunggu_semut.append({"jenis": jenis, "baki": 2.0})
		i -= 1


## Bentuk pulau: poligon radial tak seragam dengan tepi bergerigi/organik.
## Saiz purata ~3000px (jejari ~1500px).
func _bina_bentuk() -> void:
	_poligon = PackedVector2Array()
	_poligon_dalam = PackedVector2Array()
	var n: int = maxi(24, bilangan_sisi)
	var r_dasar: float = maxf(jejari, 1.0)
	for i in range(n):
		var sudut: float = TAU * float(i) / float(n)
		var gerigi: float = 0.03 if (i % 2 == 0) else -0.03
		var r: float = r_dasar * (1.0 \
			+ 0.09 * sin(sudut * 5.0 + 0.5) \
			+ 0.05 * cos(sudut * 8.0 + 1.2) \
			+ 0.035 * sin(sudut * 15.0) \
			+ gerigi)
		r = maxf(r, r_dasar * 0.82)
		var r_dalam: float = maxf(r - ketebalan, r_dasar * 0.15)
		var arah := Vector2(cos(sudut), sin(sudut))
		_poligon.append(arah * r)
		_poligon_dalam.append(arah * r_dalam)
	_kemas_kini_rupa()
	queue_redraw()


# Tanah dilukis oleh Polygon2D "Tanah"; elak isian berganda dari root.
func _draw() -> void:
	pass


## Semua hiasan (Patch*) dipotong ikut bentuk pulau supaya tak jatuh keluar.
func _kemas_hiasan() -> void:
	if _poligon_dalam.size() < 3:
		return
	for anak in get_children():
		if not (anak is Polygon2D):
			continue
		var p := anak as Polygon2D
		if not p.name.begins_with("Patch"):
			continue
		var bahagian := Geometry2D.intersect_polygons(p.polygon, _poligon_dalam)
		if bahagian.is_empty():
			p.visible = false
			continue
		var terbaik: PackedVector2Array = bahagian[0]
		var luas_terbaik: float = _luas_poligon(terbaik)
		for b in bahagian:
			var luas: float = _luas_poligon(b)
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = b
		p.polygon = terbaik


## Hiasan akar, batu dan kulat atas tanah pulau (Part 4). Deterministik supaya
## semua klien MP nampak susun atur sama. Hiasan Patch* sedia ada tidak diusik.
## Semua hiasan snap pada grid tetap 96px, satu hiasan satu sel grid.
func _bina_hiasan() -> void:
	if get_node_or_null("HiasanKoloniAnt") != null:
		return
	if _poligon_dalam.size() < 3:
		return
	var ibu := Node2D.new()
	ibu.name = "HiasanKoloniAnt"
	ibu.z_index = -7
	add_child(ibu)
	var rng := RandomNumberGenerator.new()
	rng.seed = BENIH_HIASAN
	_posisi_hiasan.clear()
	var calon: Array[Vector2] = _calon_sel_hiasan(rng)
	var guna: int = 0
	guna = _tabur_hiasan(ibu, "Akar", HIASAN_AKAR, 12, rng, 0.22, 0.32, calon, guna, JEJARI_ART_AKAR)
	guna = _tabur_hiasan(ibu, "Batu", HIASAN_BATU, 12, rng, 0.24, 0.36, calon, guna, JEJARI_ART_BATU)
	guna = _tabur_hiasan(ibu, "Kulat", HIASAN_KULAT, 16, rng, 0.22, 0.40, calon, guna, JEJARI_ART_KULAT)


## Senarai sel grid tetap yang sah untuk hiasan, dikocok deterministik.
func _calon_sel_hiasan(rng: RandomNumberGenerator) -> Array[Vector2]:
	var senarai: Array[Vector2] = []
	var kira: int = int(ceil(1300.0 / JARAK_GRID_HIASAN)) + 1
	for gy in range(-kira, kira + 1):
		for gx in range(-kira, kira + 1):
			var titik := Vector2(float(gx), float(gy)) * JARAK_GRID_HIASAN
			if titik.length() < JARAK_HIASAN_DARI_PUSAT:
				continue
			if titik.length() > 1300.0:
				continue
			if not _sah_tapak_hiasan(titik):
				continue
			senarai.append(titik)
	for i in range(senarai.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2 = senarai[i]
		senarai[i] = senarai[j]
		senarai[j] = tmp
	return senarai


func _tabur_hiasan(ibu: Node2D, label: String, teks: Texture2D, bilangan: int,
		rng: RandomNumberGenerator, skala_min: float, skala_maks: float,
		calon: Array[Vector2], mula: int, jejari_art: float) -> int:
	var berjaya: int = 0
	var guna: int = mula
	while berjaya < bilangan and guna < calon.size():
		var tapak: Vector2 = calon[guna]
		guna += 1
		var sp := Sprite2D.new()
		sp.name = "%s%02d" % [label, berjaya + 1]
		sp.texture = teks
		sp.position = tapak
		sp.rotation = rng.randf_range(-0.6, 0.6)
		var sk: float = rng.randf_range(skala_min, skala_maks)
		sp.scale = Vector2(sk, sk)
		sp.set_meta("jejari_halangan", jejari_art)
		sp.set_meta("grid_sel_hiasan", Vector2i(roundi(tapak.x / JARAK_GRID_HIASAN), roundi(tapak.y / JARAK_GRID_HIASAN)))
		ibu.add_child(sp)
		_posisi_hiasan.append(tapak)
		berjaya += 1
	return guna


func _sah_tapak_hiasan(pos: Vector2) -> bool:
	# Elak sarang, pintu terowong dan laluan utama (jejari 420 dari pusat)
	# serta tepi pulau.
	if pos.length() < JARAK_HIASAN_DARI_PUSAT:
		return false
	if not Geometry2D.is_point_in_polygon(pos, _poligon_dalam):
		return false
	if _jarak_ke_tepi(pos) < JARAK_TEPI_HIASAN:
		return false
	return true


func _jarak_ke_tepi(pos: Vector2) -> float:
	var min_j: float = INF
	var n: int = _poligon_dalam.size()
	for i in range(n):
		var a: Vector2 = _poligon_dalam[i]
		var b: Vector2 = _poligon_dalam[(i + 1) % n]
		var ab: Vector2 = b - a
		var t: float = clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d: float = pos.distance_to(a + ab * t)
		if d < min_j:
			min_j = d
	return min_j


## Sekumpulan telur dekat sarang sebagai hiasan sahaja (tiada collision/logik).
## Telur snap pada grid hiasan yang sama (sel -2/-1, -2/-1), dekat sarang
## tetapi tidak menindih sarang atau pintu.
func _bina_telur() -> void:
	if get_node_or_null("TelurSemut") != null:
		return
	var kumpulan := Node2D.new()
	kumpulan.name = "TelurSemut"
	kumpulan.z_index = -3
	add_child(kumpulan)
	var telur := [
		{"skala": 0.26, "rot": -0.12},
		{"skala": 0.22, "rot": 0.10},
		{"skala": 0.24, "rot": 0.04},
		{"skala": 0.20, "rot": -0.20},
	]
	for i in range(telur.size()):
		var data: Dictionary = telur[i]
		var sp := Sprite2D.new()
		sp.name = "Telur%02d" % (i + 1)
		sp.texture = TELUR_SEMUT
		sp.position = Vector2(SEL_TELUR[i]) * JARAK_GRID_HIASAN
		sp.rotation = float(data["rot"])
		sp.scale = Vector2.ONE * float(data["skala"])
		sp.set_meta("jejari_halangan", JEJARI_ART_TELUR)
		kumpulan.add_child(sp)


## Grid navigasi kongsi (A* semut + semakan sel bot). Dicipta selepas hiasan
## dan telur supaya semua halangan statik sudah ada.
func _bina_grid_navigasi() -> void:
	if get_node_or_null("GridNavigasi") != null:
		return
	for nama in ["Sarang", "PintuTerowong1", "PintuTerowong2"]:
		var nod := get_node_or_null(nama) as Node2D
		if nod != null:
			nod.set_meta("jejari_halangan", JEJARI_HALANGAN_SARANG if nama == "Sarang" else JEJARI_HALANGAN_PINTU)
	var grid := GRID_NAVIGASI.new()
	grid.name = "GridNavigasi"
	add_child(grid)


func grid_navigasi() -> Node:
	return get_node_or_null("GridNavigasi")


## Ambient pulau dimainkan tempatan oleh setiap klien (SP dan MP) ikut
## kedudukan pemain tempatan; tidak disiar melalui server. Server headless
## tidak mencipta pemain bunyi.
func _bina_ambient() -> void:
	if NetworkManager.mod_server:
		return
	if get_node_or_null("AmbientKoloniAnt") != null:
		return
	if not ResourceLoader.exists(BUNYI_AMBIENT):
		return
	var stream := load(BUNYI_AMBIENT) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))
	var pemain := AudioStreamPlayer.new()
	pemain.name = "AmbientKoloniAnt"
	pemain.stream = stream
	pemain.volume_db = ISIPADU_AMBIENT_SENYAP_DB
	add_child(pemain)
	_ambient_pemain = pemain


## Pemain tempatan: sama untuk SP (satu pemain) dan MP (meta local).
func _pemain_tempatan_ambient() -> Node2D:
	if not is_inside_tree():
		return null
	var calon: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if not (p is Node2D):
			continue
		if bool(p.get_meta("local", false)):
			return p as Node2D
		if calon == null and not NetworkManager.aktif:
			calon = p as Node2D
	return calon


## Isipadu sasaran 0..1 ikut jarak pemain dari pusat pulau: 1 dalam pulau,
## pudar linear sehingga 0 pada JARAK_AMBIENT_HILANG.
func _sasaran_isipadu_ambient(pos_pemain: Vector2) -> float:
	var jarak: float = pos_pemain.distance_to(global_position)
	var julat: float = maxf(JARAK_AMBIENT_HILANG - JARAK_AMBIENT_PENUH, 1.0)
	return clampf(1.0 - (jarak - JARAK_AMBIENT_PENUH) / julat, 0.0, 1.0)


func _proses_ambient(delta: float) -> void:
	if _ambient_pemain == null or not is_instance_valid(_ambient_pemain):
		return
	var pemain := _pemain_tempatan_ambient()
	var sasaran: float = 0.0
	if pemain != null:
		sasaran = _sasaran_isipadu_ambient(pemain.global_position)
	_isipadu_ambient = move_toward(_isipadu_ambient, sasaran, delta / maxf(MASA_PUDAR_AMBIENT, 0.01))
	if _isipadu_ambient <= 0.001:
		_isipadu_ambient = 0.0
		if _ambient_pemain.playing:
			_ambient_pemain.stop()
		_ambient_pemain.volume_db = ISIPADU_AMBIENT_SENYAP_DB
		return
	if not _ambient_pemain.playing:
		_ambient_pemain.volume_db = ISIPADU_AMBIENT_SENYAP_DB
		_ambient_pemain.play()
	_ambient_pemain.volume_db = lerpf(ISIPADU_AMBIENT_SENYAP_DB, ISIPADU_AMBIENT_DB, _isipadu_ambient)


func _luas_poligon(titik: PackedVector2Array) -> float:
	var luas: float = 0.0
	var n: int = titik.size()
	for i in range(n):
		var a: Vector2 = titik[i]
		var b: Vector2 = titik[(i + 1) % n]
		luas += a.x * b.y - b.x * a.y
	return absf(luas) * 0.5


## Titik bentuk pulau dalam koordinat dunia (untuk lukisan map).
func poligon_map() -> PackedVector2Array:
	var hasil := PackedVector2Array()
	for p in _poligon:
		hasil.append(to_global(p))
	return hasil
