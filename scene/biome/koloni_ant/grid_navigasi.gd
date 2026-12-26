extends Node

## Grid navigasi kongsi untuk pulau Koloni Ant.
##
## Satu grid tetap (sel 16px, sama saiz dengan tile BuildGrid) menyimpan sel
## halangan: hiasan pulau (akar, batu, kulat, telur), sarang, pintu terowong,
## objek pejal dan binaan pemain. Lantai tidak menghalang kerana lantai ialah
## zon bina (Area2D), bukan badan fizik pejal.
##
## Semut guna A* grid ini untuk patrol, kejar dan pulang ke sarang. Bot guna
## semakan sel yang sama melalui `tersekat_titik()` (di luar pulau ia tidak
## campur tangan, jadi laluan bot di pangkalan kekal seperti sedia ada).

const SEL: float = 16.0
## Jejari ruang lega di sekeliling halangan supaya badan semut tidak tersangkut.
const JEJARI_AGEN: float = 10.0
## Lapisan badan pejal: perabot/pemain (1), dinding/pintu (2|8), persekitaran.
const BODY_MASK: int = 1 | 2 | 4 | 8 | 16
## Tempoh minimum antara kemas kini halangan dinamik (binaan pemain).
const SELA_DINAMIK_MS: int = 250
## Jejari carian sel bebas terdekat (dalam sel) bila mula/tuju berada di halangan.
const CARI_SEL_MAKS: int = 24

var _ibu: Node2D = null
var _poligon: PackedVector2Array = PackedVector2Array()
var _astar := AStarGrid2D.new()
var _statik_solid: Dictionary = {}   # Vector2i -> true (luar pulau / hiasan / sarang / pintu)
var _dinamik_solid: Dictionary = {}  # Vector2i -> true (badan fizik pejal semasa)
var _halangan_statik: Array = []     # {pos: Vector2 dunia, jejari: float}
var _sedia: bool = false
var _kotor: bool = false
var _masa_kemas_terakhir: int = -100000
var _frame_dinamik: int = -1
var _versi_dinamik: int = 0
var bil_bina_statik: int = 0
var bil_kemas_dinamik: int = 0

signal grid_berubah(versi: int)


func _ready() -> void:
	add_to_group("GridNavigasi")
	_ibu = get_parent() as Node2D
	set_process(false)
	set_physics_process(false)
	if is_inside_tree():
		var tree := get_tree()
		if not tree.node_added.is_connected(_on_nod_masuk):
			tree.node_added.connect(_on_nod_masuk)
		if not tree.node_removed.is_connected(_on_nod_keluar):
			tree.node_removed.connect(_on_nod_keluar)
	_sedia_grid()


## Tanda grid kotor: hiasan/telur yang berubah akan dikemas sebelum path seterusnya.
func tanda_kotor() -> void:
	_kotor = true


## Versi set halangan. Bot memakainya untuk tahu bila cache gridnya
## perlu dikosongkan.
func versi_dinamik() -> int:
	_sedia_grid()
	_kemas_dinamik()
	return _versi_dinamik


## Adakah titik dunia ini tersekat oleh halangan di dalam pulau?
## Di luar kawasan pulau jawapannya false (bot bebas bergerak di luar).
func tersekat_titik(pos_dunia: Vector2) -> bool:
	_sedia_grid()
	if not _sedia:
		return false
	if not _dalam_pulau_dunia(pos_dunia):
		return false
	_kemas_dinamik()
	var t: Vector2i = _sel_untuk(pos_dunia)
	if not _astar.is_in_boundsv(t):
		return false
	return _astar.is_point_solid(t)


## Bolehkah titik dunia ini dilalui? Titik mesti di dalam pulau dan bukan sel
## halangan (hiasan, objek pejal atau binaan pemain).
func boleh_dilalui(pos_dunia: Vector2) -> bool:
	return _dalam_pulau_dunia(pos_dunia) and not tersekat_titik(pos_dunia)


## Laluan A* dari `mula_dunia` ke `sasaran_dunia` dalam koordinat dunia.
## Titik terakhir ialah sasaran tepat bila selnya bebas; jika tidak, titik
## tengah sel bebas terdekat. Array kosong bermakna tiada laluan.
func cari_laluan(mula_dunia: Vector2, sasaran_dunia: Vector2) -> PackedVector2Array:
	_sedia_grid()
	if not _sedia:
		return PackedVector2Array()
	_kemas_dinamik()
	var t_mula = _sel_terdekat_bebas(_sel_untuk(mula_dunia))
	var t_tuju = _sel_terdekat_bebas(_sel_untuk(sasaran_dunia))
	if t_mula == null or t_tuju == null:
		return PackedVector2Array()
	if t_mula == t_tuju:
		var hasil_sama := PackedVector2Array()
		var t_asal_sama: Vector2i = _sel_untuk(sasaran_dunia)
		if t_asal_sama == t_tuju and not _astar.is_point_solid(t_asal_sama):
			hasil_sama.append(sasaran_dunia)
		else:
			hasil_sama.append(_tengah_sel(t_tuju))
		return hasil_sama
	var ids: Array[Vector2i] = _astar.get_id_path(t_mula, t_tuju, true)
	if ids.is_empty():
		return PackedVector2Array()
	var hasil := PackedVector2Array()
	for i in range(1, ids.size()):
		hasil.append(_tengah_sel(ids[i]))
	var t_asal: Vector2i = _sel_untuk(sasaran_dunia)
	if t_asal == ids[ids.size() - 1] and not _astar.is_point_solid(t_asal):
		if hasil.is_empty():
			hasil.append(sasaran_dunia)
		else:
			hasil[hasil.size() - 1] = sasaran_dunia
	return hasil


# ---- BINA JADUAL STATIK ----

func _on_nod_masuk(nod: Node) -> void:
	if nod is Node2D:
		call_deferred("_semak_nod_masuk", nod)


func _semak_nod_masuk(nod: Node) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if _di_bekas_hiasan(nod):
		tanda_kotor()


func _on_nod_keluar(nod: Node) -> void:
	if _di_bekas_hiasan(nod):
		tanda_kotor()


func _di_bekas_hiasan(nod: Node) -> bool:
	var n: Node = nod
	while n != null:
		if n.name == "HiasanKoloniAnt" or n.name == "TelurSemut":
			return true
		n = n.get_parent()
	return false


func _sedia_grid() -> void:
	if not _sedia:
		if _ibu == null or not is_instance_valid(_ibu):
			return
		var pol = _ibu.get("_poligon_dalam")
		if not (pol is PackedVector2Array) or (pol as PackedVector2Array).size() < 3:
			return
		_poligon = pol as PackedVector2Array
		var min_g := Vector2(INF, INF)
		var max_g := Vector2(-INF, -INF)
		for p in _poligon:
			var g: Vector2 = _ibu.to_global(p)
			min_g.x = minf(min_g.x, g.x)
			min_g.y = minf(min_g.y, g.y)
			max_g.x = maxf(max_g.x, g.x)
			max_g.y = maxf(max_g.y, g.y)
		var k0 := Vector2i(int(floor(min_g.x / SEL)), int(floor(min_g.y / SEL)))
		var k1 := Vector2i(int(floor(max_g.x / SEL)), int(floor(max_g.y / SEL)))
		_astar.region = Rect2i(k0, k1 - k0 + Vector2i.ONE)
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_astar.update()
		_sedia = true
		_kotor = true
	if _kotor:
		_bina_statik_penuh()


func _bina_statik_penuh() -> void:
	bil_bina_statik += 1
	var peta_lama: Dictionary = _statik_solid
	_kumpul_halangan_statik()
	_statik_solid = {}
	# Semua sel di luar poligon pulau ialah halangan kekal.
	var reg: Rect2i = _astar.region
	for gy in range(reg.position.y, reg.end.y):
		for gx in range(reg.position.x, reg.end.x):
			var t := Vector2i(gx, gy)
			if _dalam_pulau_dunia(_tengah_sel(t)):
				continue
			_statik_solid[t] = true
	# Halangan bulat statik: hanya sel dalam kotak sempadannya disemak.
	for h in _halangan_statik:
		var pusat: Vector2 = h["pos"]
		var rr: float = float(h["jejari"]) + JEJARI_AGEN
		var x0 := int(floor((pusat.x - rr) / SEL))
		var x1 := int(floor((pusat.x + rr) / SEL))
		var y0 := int(floor((pusat.y - rr) / SEL))
		var y1 := int(floor((pusat.y + rr) / SEL))
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var t := Vector2i(gx, gy)
				if not _astar.is_in_boundsv(t) or _statik_solid.has(t):
					continue
				if _tengah_sel(t).distance_to(pusat) <= rr:
					_statik_solid[t] = true
	# Sel A* diselaraskan sekali; halangan dinamik sedia ada dikekalkan di atas.
	for gy in range(reg.position.y, reg.end.y):
		for gx in range(reg.position.x, reg.end.x):
			var t2 := Vector2i(gx, gy)
			_astar.set_point_solid(t2, _statik_solid.has(t2) or _dinamik_solid.has(t2))
	_kotor = false
	if not _peta_sama(peta_lama, _statik_solid):
		_versi_dinamik += 1
		grid_berubah.emit(_versi_dinamik)


func _peta_sama(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for t in a:
		if not b.has(t):
			return false
	return true


func _kumpul_halangan_statik() -> void:
	_halangan_statik.clear()
	# Hiasan dan telur: setiap Sprite2D ada meta jejari_halangan (px art).
	for nama_kumpulan in ["HiasanKoloniAnt", "TelurSemut"]:
		var bekas := _ibu.get_node_or_null(nama_kumpulan)
		if bekas == null:
			continue
		for anak in bekas.get_children():
			if anak is Sprite2D and anak.has_meta("jejari_halangan"):
				var sp := anak as Sprite2D
				var r: float = float(sp.get_meta("jejari_halangan")) * maxf(absf(sp.scale.x), absf(sp.scale.y))
				_halangan_statik.append({"pos": sp.global_position, "jejari": r})
	# Sarang dan pintu terowong: nod yang ada meta jejari_halangan.
	for nama in ["Sarang", "PintuTerowong1", "PintuTerowong2"]:
		var nod := _ibu.get_node_or_null(nama) as Node2D
		if nod != null and nod.has_meta("jejari_halangan"):
			_halangan_statik.append({"pos": nod.global_position, "jejari": float(nod.get_meta("jejari_halangan"))})


# ---- HALANGAN DINAMIK (BINAAN / OBJEK PEJAL) ----

func _kemas_dinamik(paksa: bool = false) -> void:
	if not _sedia:
		return
	var frame: int = Engine.get_physics_frames()
	# Hadkan satu kemas setiap bingkai walaupun ramai semut/peminta serentak.
	if frame == _frame_dinamik:
		return
	var kini: int = Time.get_ticks_msec()
	if not paksa and kini - _masa_kemas_terakhir < SELA_DINAMIK_MS:
		return
	_frame_dinamik = frame
	_masa_kemas_terakhir = kini
	bil_kemas_dinamik += 1
	var baru: Dictionary = {}
	var ruang: PhysicsDirectSpaceState2D = null
	if _ibu != null and is_instance_valid(_ibu) and _ibu.is_inside_tree():
		ruang = _ibu.get_world_2d().direct_space_state
	if ruang != null:
		var reg: Rect2i = _astar.region
		var kiri_atas: Vector2 = _tengah_sel(reg.position) - Vector2(SEL, SEL) * 0.5
		var kanan_bawah: Vector2 = _tengah_sel(reg.end - Vector2i.ONE) + Vector2(SEL, SEL) * 0.5
		var kotak := RectangleShape2D.new()
		kotak.size = kanan_bawah - kiri_atas
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = kotak
		q.transform = Transform2D(0.0, (kiri_atas + kanan_bawah) * 0.5)
		q.collision_mask = BODY_MASK
		q.collide_with_bodies = true
		q.collide_with_areas = false
		for hasil in ruang.intersect_shape(q, 1024):
			var badan := hasil.get("collider") as CollisionObject2D
			if badan == null or not is_instance_valid(badan):
				continue
			# Pemain dan semut sendiri bukan halangan.
			if badan.is_in_group("Player") or badan.is_in_group("SemutAnt"):
				continue
			var aabb: Rect2 = _aabb_dunia_badan(badan)
			if aabb.size.x <= 0.0 or aabb.size.y <= 0.0:
				continue
			var x0 := int(floor((aabb.position.x - JEJARI_AGEN) / SEL))
			var x1 := int(floor((aabb.end.x + JEJARI_AGEN) / SEL))
			var y0 := int(floor((aabb.position.y - JEJARI_AGEN) / SEL))
			var y1 := int(floor((aabb.end.y + JEJARI_AGEN) / SEL))
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var t := Vector2i(gx, gy)
					if not _astar.is_in_boundsv(t) or baru.has(t):
						continue
					var c: Vector2 = _tengah_sel(t)
					var nx: float = clampf(c.x, aabb.position.x, aabb.end.x)
					var ny: float = clampf(c.y, aabb.position.y, aabb.end.y)
					if c.distance_to(Vector2(nx, ny)) <= JEJARI_AGEN:
						baru[t] = true
	var berubah: bool = baru.size() != _dinamik_solid.size()
	for t in _dinamik_solid.keys():
		if not baru.has(t):
			_astar.set_point_solid(t, _statik_solid.has(t))
			berubah = true
	for t in baru.keys():
		if not _dinamik_solid.has(t):
			_astar.set_point_solid(t, true)
			berubah = true
	if berubah:
		_versi_dinamik += 1
	_dinamik_solid = baru


func _aabb_dunia_badan(badan: CollisionObject2D) -> Rect2:
	var ada: bool = false
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for anak in badan.get_children():
		var cs := anak as CollisionShape2D
		if cs != null and not cs.disabled and cs.shape != null:
			var r: Rect2 = cs.shape.get_rect()
			for sudut in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var wp: Vector2 = cs.global_transform * sudut
				min_p.x = minf(min_p.x, wp.x)
				min_p.y = minf(min_p.y, wp.y)
				max_p.x = maxf(max_p.x, wp.x)
				max_p.y = maxf(max_p.y, wp.y)
				ada = true
		var cp := anak as CollisionPolygon2D
		if cp != null and cp.polygon.size() >= 3:
			for p in cp.polygon:
				var wp: Vector2 = cp.global_transform * p
				min_p.x = minf(min_p.x, wp.x)
				min_p.y = minf(min_p.y, wp.y)
				max_p.x = maxf(max_p.x, wp.x)
				max_p.y = maxf(max_p.y, wp.y)
				ada = true
	if not ada:
		return Rect2()
	return Rect2(min_p, max_p - min_p)


# ---- PEMBANTU SEL ----

func _dalam_pulau_dunia(pos: Vector2) -> bool:
	if _poligon.size() < 3 or _ibu == null:
		return false
	return Geometry2D.is_point_in_polygon(_ibu.to_local(pos), _poligon)


func _sel_untuk(pos_dunia: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos_dunia.x / SEL)), int(floor(pos_dunia.y / SEL)))


func _tengah_sel(t: Vector2i) -> Vector2:
	return Vector2((float(t.x) + 0.5) * SEL, (float(t.y) + 0.5) * SEL)


func _sel_terdekat_bebas(t: Vector2i) -> Variant:
	if _astar.is_in_boundsv(t) and not _astar.is_point_solid(t):
		return t
	for r in range(1, CARI_SEL_MAKS + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(t.x + dx, t.y + dy)
				if _astar.is_in_boundsv(nb) and not _astar.is_point_solid(nb):
					return nb
	return null
