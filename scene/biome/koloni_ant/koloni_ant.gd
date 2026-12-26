@tool
extends Asteroid

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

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
const GRID_NAVIGASI := preload("res://scene/biome/koloni_ant/grid_navigasi.gd")
const JEJARI_HALANGAN_SARANG: float = 58.0
const JEJARI_HALANGAN_PINTU: float = 34.0

## Ambient pulau: gelung WAV 6 saat, volume rendah bawah bunyi semut (-22 dB)
## dan SFX lain. Main penuh dalam pulau, pudar hingga senyap bila jauh.
const BUNYI_AMBIENT := "res://assets/koloni_ant/bunyi/ambient_koloni_ant.wav"
const ISIPADU_AMBIENT_DB: float = -26.0
const ISIPADU_AMBIENT_SENYAP_DB: float = -60.0
const JARAK_AMBIENT_PENUH: float = 1600.0
const JARAK_AMBIENT_HILANG: float = 2400.0
const MASA_PUDAR_AMBIENT: float = 1.2

var _ambient_pemain: AudioStreamPlayer = null
var _isipadu_ambient: float = 0.0

var _semut_worker_hidup: int = 0
var _semut_soldier_hidup: int = 0
var _menunggu_semut: Array = []
var _rng_semut := RandomNumberGenerator.new()
var _kira_lahir_semut: int = 0
var _masa_semut_berjalan: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		_sedia_paparan_editor()
		return
	add_to_group("BiomeKoloniAnt")
	_permukaan = get_node_or_null("Tanah") as Polygon2D
	_tepi = get_node_or_null("Tepi") as Line2D
	_tepi_glow = get_node_or_null("TepiGlow") as Line2D
	_sedia_bentuk()
	_kemas_hiasan()
	_mainkan_hiasan_masuk()
	_bina_grid_navigasi()
	_bina_ambient()
	_mula_koloni_semut()


func _klien_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server

func _mainkan_hiasan_masuk() -> void:
	var senarai: Array = []
	for nama_bekas in ["HiasanKoloniAnt", "TelurSemut"]:
		var bekas := get_node_or_null(nama_bekas)
		if bekas == null:
			continue
		for anak in bekas.get_children():
			senarai.append(anak)
	AnimasiMasukRef.mainkan_hiasan(senarai, global_position)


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
	AnimasiMasukRef.mainkan(semut, AnimasiMasukRef.JENIS_SEMUT)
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
	if Engine.is_editor_hint():
		if tunjuk_grid_editor:
			_proses_paparan_editor(delta)
		return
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


# ---- Override paparan editor Koloni Ant ----

func _ed_pakai_physics() -> bool:
	return false


func _ed_ambil_poligon_mentah() -> PackedVector2Array:
	var pn := get_node_or_null("Tanah") as Polygon2D
	if pn != null and pn.polygon.size() >= 3:
		return pn.polygon.duplicate()
	var hasil := PackedVector2Array()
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
		var arah := Vector2(cos(sudut), sin(sudut))
		hasil.append(arah * r)
	return hasil


func _ed_dalam_kawasan(pos_dunia: Vector2) -> bool:
	if _ed_poligon_luar.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(to_local(pos_dunia), _ed_poligon_luar)


func _ed_tanda_semasa() -> int:
	var data: Array = [super._ed_tanda_semasa()]
	if is_inside_tree():
		for nama_bekas in ["HiasanKoloniAnt", "TelurSemut"]:
			var bekas := get_node_or_null(nama_bekas)
			if bekas == null:
				continue
			for anak in bekas.get_children():
				if anak is Sprite2D and anak.has_meta("jejari_halangan"):
					var sp := anak as Sprite2D
					data.append([sp.get_instance_id(), sp.global_transform,
						float(sp.get_meta("jejari_halangan")), sp.visible])
		for nama in ["Sarang", "PintuTerowong1", "PintuTerowong2"]:
			var nod := get_node_or_null(nama) as Node2D
			if nod != null:
				var j: float = float(nod.get_meta("jejari_halangan")) if nod.has_meta("jejari_halangan") else -1.0
				data.append([nod.get_instance_id(), nod.global_transform, j])
	return hash(data)


func _ed_bina_data() -> void:
	_ed_sel_halangan.clear()
	_ed_poligon_luar = _ed_ambil_poligon_mentah()
	_ed_poligon_dalam = _ed_kira_dalam(_ed_poligon_luar)
	_ed_region = _ed_kira_region(_ed_poligon_luar)
	_ed_kumpul_dekor()
	_ed_kumpul_binaan()


func _ed_kumpul_dekor() -> void:
	if _ed_region.size.x <= 0 or _ed_region.size.y <= 0 or not is_inside_tree():
		return
	var sel_saiz: float = float(GRID_NAVIGASI.SEL)
	var agen: float = float(GRID_NAVIGASI.JEJARI_AGEN)
	var halangan: Array = []
	for nama_bekas in ["HiasanKoloniAnt", "TelurSemut"]:
		var bekas := get_node_or_null(nama_bekas)
		if bekas == null:
			continue
		for anak in bekas.get_children():
			if anak is Sprite2D and anak.has_meta("jejari_halangan"):
				var sp := anak as Sprite2D
				var r: float = float(sp.get_meta("jejari_halangan")) * maxf(absf(sp.scale.x), absf(sp.scale.y))
				halangan.append({"pos": sp.global_position, "jejari": r})
	for nama in ["Sarang", "PintuTerowong1", "PintuTerowong2"]:
		var nod := get_node_or_null(nama) as Node2D
		if nod == null:
			continue
		var r: float = float(nod.get_meta("jejari_halangan")) if nod.has_meta("jejari_halangan") else (JEJARI_HALANGAN_SARANG if nama == "Sarang" else JEJARI_HALANGAN_PINTU)
		halangan.append({"pos": nod.global_position, "jejari": r})
	for h in halangan:
		var pusat: Vector2 = h["pos"]
		var rr: float = float(h["jejari"]) + agen
		var x0 := int(floor((pusat.x - rr) / sel_saiz))
		var x1 := int(floor((pusat.x + rr) / sel_saiz))
		var y0 := int(floor((pusat.y - rr) / sel_saiz))
		var y1 := int(floor((pusat.y + rr) / sel_saiz))
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var t := Vector2i(gx, gy)
				if not _ed_region.has_point(t):
					continue
				if _ed_tengah_sel(t).distance_to(pusat) <= rr:
					_ed_sel_halangan[t] = true


## Bentuk pulau: poligon radial tak seragam dengan tepi bergerigi/organik.
## Saiz purata ~3000px (jejari ~1500px). Bentuk utama dibaca daripada
## Tanah.polygon dalam scene; formula ini sandaran jika poligon tiada.
func _bina_bentuk() -> void:
	_poligon = PackedVector2Array()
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
		var arah := Vector2(cos(sudut), sin(sudut))
		_poligon.append(arah * r)
	_kira_poligon_dalam()
	_kemas_kini_rupa()
	queue_redraw()


# Tanah dilukis oleh Polygon2D "Tanah"; elak isian berganda dari root.
func _draw() -> void:
	if Engine.is_editor_hint() and tunjuk_grid_editor:
		_ed_lukis_paparan()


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
	pemain.bus = Sfx.bus_sfx()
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
