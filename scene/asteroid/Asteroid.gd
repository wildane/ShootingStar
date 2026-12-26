@tool
class_name Asteroid
extends Node2D

const SKRIP_GRID_NAVIGASI_ASTEROID := preload("res://scene/asteroid/grid_navigasi.gd")

## Asteroid besar — BUKAN meteorit yang boleh dilombong. Ia bongkah batu pejal
## yang TIDAK menghalang pemain: tiada kolider, jadi pemain boleh terbang
## terus menembusinya dan berada di ruang dalamnya untuk membina pangkalan.
##
## Semakan bentuk menggunakan poligon sebenar asteroid (bukan bulatan,
## silinder atau kotak), jadi kawasan bina dan pengesanan "di dalam asteroid"
## mengikut lekuk batu yang dilukis.

@export var jejari: float = 150.0
@export var bilangan_sisi: int = 28
## Jarak ke dalam dari tepi batu. Tile grid mesti berada sekurang-kurangnya
## sejauh ini dari tepi supaya ia tidak tergantung di luar asteroid.
@export var ketebalan: float = 26.0
@export var warna_batu: Color = Color(0.15, 0.18, 0.25, 1.0)
@export var warna_tepi: Color = Color(0.36, 0.72, 0.95, 0.55)
## Tukar state pemain (Base di dalam / Angkasa di luar) secara automatik.
@export var tukar_state_pemain: bool = true
## Paparan bantuan editor sahaja: garis grid 16 px + lorek sel halangan.
## Default off; tiada kesan semasa permainan.
@export var tunjuk_grid_editor: bool = false:
	set(nilai):
		tunjuk_grid_editor = nilai
		if Engine.is_editor_hint() and is_inside_tree():
			_ed_atur_proses()
			if tunjuk_grid_editor:
				_ed_kemas_data()
			else:
				_ed_tanda = -1
			queue_redraw()

const WARNA_GRID_EDITOR: Color = Color(0.35, 0.9, 1.0, 0.22)
const WARNA_HALANGAN_EDITOR: Color = Color(1.0, 0.25, 0.2, 0.34)
const WARNA_SEMPADAN_EDITOR: Color = Color(1.0, 0.85, 0.2, 0.65)
const SEL_EDITOR_MS: float = 0.2

@onready var _permukaan: Polygon2D = get_node_or_null("Permukaan") as Polygon2D
@onready var _tepi: Line2D = get_node_or_null("Tepi") as Line2D
@onready var _tepi_glow: Line2D = get_node_or_null("TepiGlow") as Line2D

## Saiz tekstur permukaan batu (asteroid_surface.png) dalam piksel.
const SAIZ_TEKSTUR: float = 1024.0

var _poligon: PackedVector2Array = PackedVector2Array()
var _poligon_dalam: PackedVector2Array = PackedVector2Array()

var _pemain: Node2D = null
var _pemain_dalam: bool = false

# Data paparan editor sahaja (tidak disentuh semasa permainan).
var _ed_tanda: int = -1
var _ed_masa: float = 0.0
var _ed_poligon_luar: PackedVector2Array = PackedVector2Array()
var _ed_poligon_dalam: PackedVector2Array = PackedVector2Array()
var _ed_region: Rect2i = Rect2i()
var _ed_sel_halangan: Dictionary = {}

func _ready() -> void:
	if Engine.is_editor_hint():
		_sedia_paparan_editor()
		return
	add_to_group("Asteroid")
	_sedia_bentuk()
	_bina_grid_navigasi_asteroid()

func _bina_grid_navigasi_asteroid() -> void:
	if get_node_or_null("GridNavigasi") != null:
		return
	var grid := SKRIP_GRID_NAVIGASI_ASTEROID.new()
	grid.name = "GridNavigasi"
	add_child(grid)

func grid_navigasi() -> Node:
	return get_node_or_null("GridNavigasi")

# Bentuk utama diambil daripada poligon dalam scene (Permukaan.polygon) supaya
# boleh dilihat dan dilaras dalam editor. Formula hanya dipakai jika scene
# tiada poligon.
func _sedia_bentuk() -> void:
	if _permukaan != null and _permukaan.polygon.size() >= 3:
		_poligon = _permukaan.polygon.duplicate()
		_kira_poligon_dalam()
		_kemas_kini_rupa()
		queue_redraw()
		return
	_bina_bentuk()

func _bina_bentuk() -> void:
	_poligon = PackedVector2Array()
	for i in range(bilangan_sisi):
		var sudut: float = TAU * float(i) / float(bilangan_sisi)
		# Sedikit tak seragam supaya nampak seperti batu, bukan bulatan sempurna.
		var r: float = jejari * (1.0 + 0.09 * sin(sudut * 3.0 + 0.7) + 0.05 * cos(sudut * 5.0))
		var arah := Vector2(cos(sudut), sin(sudut))
		_poligon.append(arah * r)
	_kira_poligon_dalam()

	# Tiada StaticBody2D / CollisionPolygon2D di sini dengan sengaja: asteroid
	# tidak menyekat pemain, jadi pemain boleh terbang masuk terus.
	_kemas_kini_rupa()
	queue_redraw()

# Kawasan bina dalam asteroid dikira daripada poligon luar, jadi laras bentuk
# dalam scene turut mengubah kawasan bina.
func _kira_poligon_dalam() -> void:
	_poligon_dalam = PackedVector2Array()
	var r_min: float = jejari * 0.15
	for p in _poligon:
		var r: float = p.length()
		var r_dalam: float = maxf(r - ketebalan, r_min)
		if r > 0.0:
			_poligon_dalam.append(p / r * r_dalam)
		else:
			_poligon_dalam.append(Vector2.ZERO)

# Isi bentuk batu dengan tekstur permukaan (kawah, habuk, rekahan) dan
# selaraskan garis tepi dengan poligon yang sama.
func _kemas_kini_rupa() -> void:
	if _poligon.size() < 3:
		return

	if _permukaan:
		_permukaan.polygon = _poligon
		# Petakan SATU tekstur penuh merentasi batu supaya kawah tidak berulang.
		var r_maks: float = 1.0
		for p in _poligon:
			r_maks = maxf(r_maks, p.length())
		var skala: float = SAIZ_TEKSTUR / (2.0 * r_maks)
		_permukaan.texture_scale = Vector2(skala, skala)
		_permukaan.texture_offset = Vector2(SAIZ_TEKSTUR * 0.5, SAIZ_TEKSTUR * 0.5)

	if _tepi:
		_tepi.points = _poligon
		_tepi.default_color = warna_tepi
	if _tepi_glow:
		_tepi_glow.points = _poligon

func _draw() -> void:
	if Engine.is_editor_hint():
		if tunjuk_grid_editor:
			_ed_lukis_paparan()
		return
	if _poligon.size() < 3:
		return
	# Warna asas di bawah tekstur: pastikan tiada lubang jika tekstur gagal dimuat.
	draw_colored_polygon(_poligon, warna_batu)

# ==========================================
# PAPARAN BANTUAN EDITOR (tiada kesan permainan)
# ==========================================

func _ed_pakai_physics() -> bool:
	return true


func _ed_atur_proses() -> void:
	if _ed_pakai_physics():
		set_physics_process(tunjuk_grid_editor)
	else:
		set_process(tunjuk_grid_editor)


func _sedia_paparan_editor() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if tree != null:
		if not tree.node_added.is_connected(_ed_on_tree_changed):
			tree.node_added.connect(_ed_on_tree_changed)
		if not tree.node_removed.is_connected(_ed_on_tree_changed):
			tree.node_removed.connect(_ed_on_tree_changed)
	_ed_atur_proses()
	if tunjuk_grid_editor:
		_ed_kemas_data()
	else:
		_ed_tanda = -1
	queue_redraw()


func _ed_on_tree_changed(_nod: Node = null) -> void:
	_ed_tanda = -1


func _ed_kemas_data() -> void:
	if not is_inside_tree():
		return
	_ed_tanda = _ed_tanda_semasa()
	_ed_bina_data()
	queue_redraw()


func _proses_paparan_editor(delta: float) -> void:
	if not tunjuk_grid_editor:
		return
	_ed_masa += delta
	if _ed_masa < SEL_EDITOR_MS:
		return
	_ed_masa = 0.0
	var tanda := _ed_tanda_semasa()
	if tanda != _ed_tanda:
		_ed_tanda = tanda
		_ed_bina_data()
		queue_redraw()


func _ed_ambil_poligon_mentah() -> PackedVector2Array:
	var pn := get_node_or_null("Permukaan") as Polygon2D
	if pn != null and pn.polygon.size() >= 3:
		return pn.polygon.duplicate()
	var hasil := PackedVector2Array()
	for i in range(bilangan_sisi):
		var sudut: float = TAU * float(i) / float(maxi(bilangan_sisi, 1))
		var r: float = jejari * (1.0 + 0.09 * sin(sudut * 3.0 + 0.7) + 0.05 * cos(sudut * 5.0))
		hasil.append(Vector2(cos(sudut), sin(sudut)) * r)
	return hasil


func _ed_kira_dalam(luar: PackedVector2Array) -> PackedVector2Array:
	var hasil := PackedVector2Array()
	var r_min: float = jejari * 0.15
	for p in luar:
		var r: float = p.length()
		var r_dalam: float = maxf(r - ketebalan, r_min)
		if r > 0.0:
			hasil.append(p / r * r_dalam)
		else:
			hasil.append(Vector2.ZERO)
	return hasil


func _ed_kira_region(poligon: PackedVector2Array) -> Rect2i:
	if poligon.size() < 3 or not is_inside_tree():
		return Rect2i()
	var min_g := Vector2(INF, INF)
	var max_g := Vector2(-INF, -INF)
	for p in poligon:
		var g: Vector2 = to_global(p)
		min_g.x = minf(min_g.x, g.x)
		min_g.y = minf(min_g.y, g.y)
		max_g.x = maxf(max_g.x, g.x)
		max_g.y = maxf(max_g.y, g.y)
	var sel: float = float(SKRIP_GRID_NAVIGASI_ASTEROID.SEL)
	var k0 := Vector2i(int(floor(min_g.x / sel)), int(floor(min_g.y / sel)))
	var k1 := Vector2i(int(floor(max_g.x / sel)), int(floor(max_g.y / sel)))
	return Rect2i(k0, k1 - k0 + Vector2i.ONE)


func _ed_tengah_sel(t: Vector2i) -> Vector2:
	var sel: float = float(SKRIP_GRID_NAVIGASI_ASTEROID.SEL)
	return Vector2((float(t.x) + 0.5) * sel, (float(t.y) + 0.5) * sel)


func _ed_cari_build_grid() -> Node:
	if is_inside_tree():
		var bg := get_tree().get_first_node_in_group("BuildGrid")
		if bg != null:
			return bg
	if get_parent() != null:
		return get_parent().get_node_or_null("BuildGrid")
	return null


func _ed_dalam_kawasan(pos_dunia: Vector2) -> bool:
	if _ed_poligon_dalam.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(to_local(pos_dunia), _ed_poligon_dalam)


func _ed_tanda_semasa() -> int:
	var data: Array = [
		_ed_ambil_poligon_mentah(), jejari, bilangan_sisi, ketebalan,
	]
	var bg := _ed_cari_build_grid()
	if bg != null:
		data.append(bg.get("_tile"))
	if is_inside_tree():
		var sudah: Dictionary = {}
		for nama in SKRIP_GRID_NAVIGASI_ASTEROID.KELOMPOK_PERABOT:
			for nod in get_tree().get_nodes_in_group(nama):
				if not is_instance_valid(nod) or not (nod is Node2D) or nod.is_queued_for_deletion():
					continue
				var id: int = nod.get_instance_id()
				if sudah.has(id):
					continue
				sudah[id] = true
				data.append([id, (nod as Node2D).global_transform])
	return hash(data)


func _ed_bina_data() -> void:
	_ed_sel_halangan.clear()
	_ed_poligon_luar = _ed_ambil_poligon_mentah()
	_ed_poligon_dalam = _ed_kira_dalam(_ed_poligon_luar)
	_ed_region = _ed_kira_region(_ed_poligon_dalam)
	_ed_kumpul_binaan()


func _ed_kumpul_binaan() -> void:
	if _ed_region.size.x <= 0 or _ed_region.size.y <= 0:
		return
	var sel_saiz: float = float(SKRIP_GRID_NAVIGASI_ASTEROID.SEL)
	var bg := _ed_cari_build_grid()
	if bg != null:
		var tiles = bg.get("_tile")
		if tiles is Dictionary:
			for g in (tiles as Dictionary):
				if not (g is Vector2i):
					continue
				var jenis: int = int((tiles as Dictionary)[g])
				if jenis != SKRIP_GRID_NAVIGASI_ASTEROID.JENIS_DINDING \
						and jenis != SKRIP_GRID_NAVIGASI_ASTEROID.JENIS_PINTU:
					continue
				if not _ed_region.has_point(g):
					continue
				if _ed_dalam_kawasan(_ed_tengah_sel(g)):
					_ed_sel_halangan[g] = true
	if not is_inside_tree():
		return
	var sudah: Dictionary = {}
	for nama in SKRIP_GRID_NAVIGASI_ASTEROID.KELOMPOK_PERABOT:
		for nod in get_tree().get_nodes_in_group(nama):
			if not is_instance_valid(nod) or not (nod is Node) or nod.is_queued_for_deletion():
				continue
			var id: int = nod.get_instance_id()
			if sudah.has(id):
				continue
			sudah[id] = true
			var aabb := _ed_aabb_keseluruhan(nod)
			if aabb.size.x <= 0.0 or aabb.size.y <= 0.0:
				continue
			var x0 := int(floor(aabb.position.x / sel_saiz))
			var x1 := int(floor(aabb.end.x / sel_saiz))
			var y0 := int(floor(aabb.position.y / sel_saiz))
			var y1 := int(floor(aabb.end.y / sel_saiz))
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var t := Vector2i(gx, gy)
					if not _ed_region.has_point(t) or _ed_sel_halangan.has(t):
						continue
					if not _ed_dalam_kawasan(_ed_tengah_sel(t)):
						continue
					var sel_rect := Rect2(Vector2(float(gx) * sel_saiz, float(gy) * sel_saiz), Vector2(sel_saiz, sel_saiz))
					if sel_rect.intersects(aabb):
						_ed_sel_halangan[t] = true


func _ed_aabb_keseluruhan(nod: Node) -> Rect2:
	var acc: Array = [Vector2(INF, INF), Vector2(-INF, -INF), false]
	_ed_kumpul_bentuk(nod, acc)
	if not bool(acc[2]):
		return Rect2()
	var min_p: Vector2 = acc[0]
	var max_p: Vector2 = acc[1]
	return Rect2(min_p, max_p - min_p)


func _ed_kumpul_bentuk(nod: Node, acc: Array) -> void:
	if nod is CollisionShape2D:
		var cs := nod as CollisionShape2D
		if not cs.disabled and cs.shape != null:
			var r: Rect2 = cs.shape.get_rect()
			for sudut in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var wp: Vector2 = cs.global_transform * sudut
				acc[0].x = minf(acc[0].x, wp.x)
				acc[0].y = minf(acc[0].y, wp.y)
				acc[1].x = maxf(acc[1].x, wp.x)
				acc[1].y = maxf(acc[1].y, wp.y)
				acc[2] = true
	elif nod is CollisionPolygon2D:
		var cp := nod as CollisionPolygon2D
		if not cp.disabled and cp.polygon.size() >= 3:
			for p in cp.polygon:
				var wp: Vector2 = cp.global_transform * p
				acc[0].x = minf(acc[0].x, wp.x)
				acc[0].y = minf(acc[0].y, wp.y)
				acc[1].x = maxf(acc[1].x, wp.x)
				acc[1].y = maxf(acc[1].y, wp.y)
				acc[2] = true
	for anak in nod.get_children():
		_ed_kumpul_bentuk(anak, acc)


func _ed_lukis_paparan() -> void:
	if _ed_region.size.x <= 0 or _ed_region.size.y <= 0:
		return
	var sel_saiz: float = float(SKRIP_GRID_NAVIGASI_ASTEROID.SEL)
	# Lorek sel halangan (gabung sel bersebelahan mengikut baris).
	var baris: Dictionary = {}
	for t in _ed_sel_halangan:
		if not (t is Vector2i):
			continue
		var y: int = (t as Vector2i).y
		if not baris.has(y):
			baris[y] = []
		(baris[y] as Array).append((t as Vector2i).x)
	for y in baris:
		var xs: Array = baris[y]
		xs.sort()
		var i: int = 0
		while i < xs.size():
			var mula: int = int(xs[i])
			var akhir: int = mula
			while i + 1 < xs.size() and int(xs[i + 1]) == akhir + 1:
				i += 1
				akhir += 1
			var x0: float = float(mula) * sel_saiz
			var x1: float = float(akhir + 1) * sel_saiz
			var y0: float = float(int(y)) * sel_saiz
			var y1: float = float(int(y) + 1) * sel_saiz
			var pts := PackedVector2Array([
				to_local(Vector2(x0, y0)), to_local(Vector2(x1, y0)),
				to_local(Vector2(x1, y1)), to_local(Vector2(x0, y1)),
			])
			draw_colored_polygon(pts, WARNA_HALANGAN_EDITOR)
			i += 1
	# Garis tile 16 px sepanjang kawasan berkaitan.
	var k0: Vector2i = _ed_region.position
	var k1: Vector2i = _ed_region.end
	var wx0: float = float(k0.x) * sel_saiz
	var wx1: float = float(k1.x) * sel_saiz
	var wy0: float = float(k0.y) * sel_saiz
	var wy1: float = float(k1.y) * sel_saiz
	for gx in range(k0.x, k1.x + 1):
		var x: float = float(gx) * sel_saiz
		draw_line(to_local(Vector2(x, wy0)), to_local(Vector2(x, wy1)), WARNA_GRID_EDITOR, 1.0)
	for gy in range(k0.y, k1.y + 1):
		var y: float = float(gy) * sel_saiz
		draw_line(to_local(Vector2(wx0, y)), to_local(Vector2(wx1, y)), WARNA_GRID_EDITOR, 1.0)
	# Sempadan kawasan (poligon luar dan dalam).
	_ed_lukis_garis_poligon(_ed_poligon_luar, WARNA_SEMPADAN_EDITOR, 2.0)
	_ed_lukis_garis_poligon(_ed_poligon_dalam, WARNA_SEMPADAN_EDITOR, 1.5)


func _ed_lukis_garis_poligon(poligon: PackedVector2Array, warna: Color, tebal: float) -> void:
	if poligon.size() < 3:
		return
	var pts := PackedVector2Array(poligon)
	pts.append(poligon[0])
	draw_polyline(pts, warna, tebal, true)


# Bolehkah tile dibina pada posisi dunia ini? Dipanggil oleh BuildGrid.
# Ikut bentuk sebenar batu: tile mesti berada dalam kawasan dalam asteroid.
func boleh_bina_di(pos_dunia: Vector2) -> bool:
	return dalam_asteroid(pos_dunia)

# Adakah posisi dunia ini berada di dalam asteroid?
func dalam_asteroid(pos_dunia: Vector2) -> bool:
	if _poligon_dalam.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(to_local(pos_dunia), _poligon_dalam)

## Titik bentuk asteroid dalam koordinat dunia (untuk lukisan map).
func poligon_map() -> PackedVector2Array:
	var hasil := PackedVector2Array()
	for p in _poligon:
		hasil.append(to_global(p))
	return hasil

# ==========================================
# TUKAR STATE PEMAIN (dalam = Base, luar = Angkasa)
# ==========================================
func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		if tunjuk_grid_editor:
			_proses_paparan_editor(delta)
		return
	if not tukar_state_pemain:
		return

	var pemain: Node2D = _pemain
	if pemain == null or not is_instance_valid(pemain) or not pemain.is_in_group("Player"):
		pemain = get_tree().get_first_node_in_group("Player") as Node2D
	if pemain == null or not is_instance_valid(pemain):
		_pemain = null
		return

	var dalam: bool = dalam_asteroid(pemain.global_position)
	if pemain != _pemain:
		# Kali pertama jumpa pemain: ikut posisi semasa tanpa tukar state,
		# supaya state awal level tidak terganggu.
		_pemain = pemain
		_pemain_dalam = dalam
		return

	if dalam == _pemain_dalam:
		return
	_pemain_dalam = dalam
	_tukar_state_pemain(pemain, dalam)

func _tukar_state_pemain(pemain: Node2D, ke_dalam: bool) -> void:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm == null or not sm.has_method("tukar_state"):
		return
	var nama: String = "BaseState" if ke_dalam else "AngkasaState"
	var state_baru := sm.get_node_or_null(nama)
	if state_baru and sm.get("state_sekarang") != state_baru:
		sm.tukar_state(state_baru)
