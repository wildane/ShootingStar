extends Node

## Grid navigasi untuk asteroid pangkalan.
##
## Selaras dengan `scene/biome/koloni_ant/grid_navigasi.gd`: sel 16px, asal
## dunia sama dengan BuildGrid, dan pusat sel di dunia ialah `sel * 16 + 8`.
## Grid ini dalam group `GridNavigasi`, jadi bot boleh mencarinya dengan cara
## yang sama seperti pulau Koloni Ant.
##
## Hanya sel yang mempunyai tile lantai (Floor) di dalam asteroid yang boleh
## dilalui. Sel tanpa lantai, batu asteroid, dinding, pintu dan perabot
## (termasuk Pintu/PerabotNeutral) ialah halangan statik. Pemain dan mob
## (badan fizik) ialah halangan dinamik yang dikemas kini ikut kedudukan.
## Perubahan BuildGrid dan objek perabot (bina/musnah, termasuk sync server MP)
## dikesan automatik; `versi_dinamik()` naik bila peta boleh lalu berubah.

const SEL: float = 16.0
const JENIS_LANTAI: int = 0
const JENIS_DINDING: int = 1
const JENIS_PINTU: int = 2
## Jejari ruang lega di sekeliling halangan dinamik supaya badan tidak tersangkut.
const JEJARI_AGEN: float = 10.0
## Lapisan badan dinamik: pemain/perabot (1), struktur (2), persekitaran (4/8/16)
## dan mob (128). Sama seperti Ant dengan tambahan mob asteroid.
const BODY_MASK: int = 1 | 2 | 4 | 8 | 16 | 128
## Jejari carian sel bebas terdekat (dalam sel) bila mula/tuju di halangan.
const CARI_SEL_MAKS: int = 24
## Selang semakan statik/dinamik (ms). Tujuan: elak bina semula setiap bingkai.
const SELANG_STATIK_MS: int = 50
const SELANG_DINAMIK_MS: int = 40
## Kumpulan objek pejal sebenar di atas asteroid. BuildGrid tile dikesan
## melalui data `_tile` (jenis Floor/Wall/Door); perabot melalui kumpulan ini.
const KELOMPOK_PERABOT: Array[String] = [
	"Furniture", "PerabotNeutral", "Pintu", "SolarModule", "PowerInverter",
	"SpaceFactory", "Kitchen", "Smelter", "Relau", "StesenCas",
	"ResearchTable", "Turret", "Storage",
]

signal grid_berubah(versi: int)

var _ibu: Node2D = null
var _astar := AStarGrid2D.new()
var _poligon_dalam_dunia: PackedVector2Array = PackedVector2Array()
var _poligon_luar_dunia: PackedVector2Array = PackedVector2Array()
var _sedia: bool = false
var _versi_dinamik: int = 0
var _tanda_keadaan: String = ""
var _peta_boleh: Dictionary = {}    # Vector2i -> true (sel boleh dilalui, termasuk dinamik)
var _statik_boleh: Dictionary = {}  # Vector2i -> true (sel boleh dilalui tanpa dinamik)
var _dinamik_solid: Dictionary = {} # Vector2i -> true (disekat badan dinamik)
var _frame_dinamik: int = -1
var _ms_statik_akhir: int = 0
var _ms_dinamik_akhir: int = 0
var _floor: Dictionary = {}         # Vector2i -> true (tile Floor)
var _dinding: Dictionary = {}       # Vector2i -> true (tile Wall)
var _pintu: Dictionary = {}         # Vector2i -> true (tile Door)
var _perabot: Dictionary = {}       # Vector2i -> true (perabot/pintu fizikal)


func _ready() -> void:
	add_to_group("GridNavigasi")
	_ibu = get_parent() as Node2D
	set_process(true)
	_sedia_grid()
	_kemas_kini(true)


func _process(_delta: float) -> void:
	_sedia_grid()
	_kemas_kini()
	_kemas_dinamik()


## Versi peta boleh lalu. Bot boleh guna nilai ini untuk tahu bila cache
## laluan perlu dikosongkan.
func versi_dinamik() -> int:
	_kemas_kini()
	_kemas_dinamik()
	return _versi_dinamik


## Adakah titik dunia ini tersekat oleh halangan asteroid?
## Di luar kawasan batu asteroid jawapannya false (ruang bebas di luar).
## Di dalam batu asteroid tetapi tanpa lantai atau bertindih halangan = true.
func tersekat_titik(pos_dunia: Vector2) -> bool:
	_kemas_kini()
	_kemas_dinamik()
	if not _sedia:
		return false
	if not _dalam_batu(pos_dunia):
		return false
	if not _dalam_asteroid(pos_dunia):
		return true
	var t: Vector2i = sel_untuk(pos_dunia)
	if not _astar.is_in_boundsv(t):
		return true
	return not _peta_boleh.has(t)


## Bolehkah titik dunia ini dilalui? Titik mesti berada di dalam asteroid,
## ada lantai dan bukan sel halangan.
func boleh_dilalui(pos_dunia: Vector2) -> bool:
	return _dalam_asteroid(pos_dunia) and not tersekat_titik(pos_dunia)


## Semakan terus bagi satu sel grid (koordinat sel dunia, 16px).
## Return: {sel, dalam_asteroid, ada_floor, boleh_dilalui, tersekat, sebab}
## `sebab`: "" (boleh lalu), "tiada_floor", "batu_asteroid", "luar_asteroid",
## "dinding", "pintu", "perabot" atau "dinamik".
func semak_sel(sel: Vector2i) -> Dictionary:
	_kemas_kini()
	_kemas_dinamik(true)
	var pusat: Vector2 = tengah_sel(sel)
	var dalam: bool = _dalam_asteroid(pusat)
	var di_batu: bool = _dalam_batu(pusat)
	var ada_floor: bool = dalam and _floor.has(sel)
	var boleh: bool = _peta_boleh.has(sel)
	var sebab := ""
	if not dalam:
		sebab = "batu_asteroid" if di_batu else "luar_asteroid"
	elif _dinding.has(sel):
		sebab = "dinding"
	elif _pintu.has(sel):
		sebab = "pintu"
	elif not ada_floor:
		sebab = "tiada_floor"
	elif _perabot.has(sel):
		sebab = "perabot"
	elif _dinamik_solid.has(sel):
		sebab = "dinamik"
	elif not boleh:
		sebab = "halangan"
	return {
		"sel": sel,
		"dalam_asteroid": dalam,
		"ada_floor": ada_floor,
		"boleh_dilalui": boleh,
		"tersekat": not boleh,
		"sebab": sebab,
	}


## Adakah sel ini sel boleh lalu?
func boleh_dilalui_sel(sel: Vector2i) -> bool:
	_kemas_kini()
	_kemas_dinamik(true)
	return _peta_boleh.has(sel)


## Adakah sel ini halangan / tidak boleh lalu?
func tersekat_sel(sel: Vector2i) -> bool:
	return not boleh_dilalui_sel(sel)


## Adakah sel ini mempunyai tile Floor di asteroid?
func ada_floor(sel: Vector2i) -> bool:
	_kemas_kini()
	return _dalam_asteroid(tengah_sel(sel)) and _floor.has(sel)


## Koordinat sel dunia untuk satu titik dunia (asal dan skala BuildGrid).
func sel_untuk(pos_dunia: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos_dunia.x / SEL)), int(floor(pos_dunia.y / SEL)))


## Pusat dunia bagi satu sel grid: sel * 16 + 8.
func tengah_sel(sel: Vector2i) -> Vector2:
	return Vector2((float(sel.x) + 0.5) * SEL, (float(sel.y) + 0.5) * SEL)


## Laluan A* dari `mula_dunia` ke `sasaran_dunia` dalam koordinat dunia.
## Titik terakhir ialah sasaran tepat bila selnya bebas; jika tidak, titik
## tengah sel bebas terdekat. Array kosong bermakna tiada laluan.
func cari_laluan(mula_dunia: Vector2, sasaran_dunia: Vector2) -> PackedVector2Array:
	_kemas_kini()
	_kemas_dinamik(true)
	if not _sedia:
		return PackedVector2Array()
	var t_mula = _sel_terdekat_bebas(sel_untuk(mula_dunia))
	var t_tuju = _sel_terdekat_bebas(sel_untuk(sasaran_dunia))
	if t_mula == null or t_tuju == null:
		return PackedVector2Array()
	if t_mula == t_tuju:
		var hasil_sama := PackedVector2Array()
		var t_asal_sama: Vector2i = sel_untuk(sasaran_dunia)
		if t_asal_sama == t_tuju and _peta_boleh.has(t_asal_sama):
			hasil_sama.append(sasaran_dunia)
		else:
			hasil_sama.append(tengah_sel(t_tuju))
		return hasil_sama
	var ids: Array[Vector2i] = _astar.get_id_path(t_mula, t_tuju, true)
	if ids.is_empty():
		return PackedVector2Array()
	var hasil := PackedVector2Array()
	for i in range(1, ids.size()):
		hasil.append(tengah_sel(ids[i]))
	var t_asal: Vector2i = sel_untuk(sasaran_dunia)
	if t_asal == ids[ids.size() - 1] and _peta_boleh.has(t_asal):
		if hasil.is_empty():
			hasil.append(sasaran_dunia)
		else:
			hasil[hasil.size() - 1] = sasaran_dunia
	return hasil


# ---- BINA JADUAL ----

func _sedia_grid() -> void:
	if _sedia or _ibu == null or not is_instance_valid(_ibu):
		return
	var pol = _ibu.get("_poligon_dalam")
	if not (pol is PackedVector2Array) or (pol as PackedVector2Array).size() < 3:
		return
	_poligon_dalam_dunia = PackedVector2Array()
	for p in (pol as PackedVector2Array):
		_poligon_dalam_dunia.append(_ibu.to_global(p))
	var luar = _ibu.get("_poligon")
	_poligon_luar_dunia = PackedVector2Array()
	if luar is PackedVector2Array and (luar as PackedVector2Array).size() >= 3:
		for p in (luar as PackedVector2Array):
			_poligon_luar_dunia.append(_ibu.to_global(p))
	else:
		_poligon_luar_dunia = _poligon_dalam_dunia.duplicate()
	var min_g := Vector2(INF, INF)
	var max_g := Vector2(-INF, -INF)
	for p in _poligon_dalam_dunia:
		min_g.x = minf(min_g.x, p.x)
		min_g.y = minf(min_g.y, p.y)
		max_g.x = maxf(max_g.x, p.x)
		max_g.y = maxf(max_g.y, p.y)
	var k0 := Vector2i(int(floor(min_g.x / SEL)), int(floor(min_g.y / SEL)))
	var k1 := Vector2i(int(floor(max_g.x / SEL)), int(floor(max_g.y / SEL)))
	_astar.region = Rect2i(k0, k1 - k0 + Vector2i.ONE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()
	_sedia = true
	_tanda_keadaan = ""


func _kemas_kini(paksa: bool = false) -> void:
	_sedia_grid()
	if not _sedia:
		return
	var kini := Time.get_ticks_msec()
	if not paksa and _ms_statik_akhir > 0 and kini - _ms_statik_akhir < SELANG_STATIK_MS:
		return
	_ms_statik_akhir = kini
	# Pastikan BuildGrid wujud dahulu; jika belum, grid kekal semua halangan
	# sehingga tanda keadaan berubah (contoh tile server tiba di klien MP).
	var tanda: String = _tanda_semasa()
	if not paksa and tanda == _tanda_keadaan:
		return
	if tanda == _tanda_keadaan:
		return
	_tanda_keadaan = tanda
	_bina_ulang()


func _tanda_semasa() -> String:
	if _ibu == null or not is_instance_valid(_ibu):
		return ""
	# Cincangan murah: hash semua tile dan transform perabot (2 tempat perpuluhan,
	# sama seperti tanda teks lama) tanpa susun kunci atau bina string besar.
	var h: int = 2166136261
	var bg: Node = _cari_build_grid()
	if bg != null:
		var tiles = bg.get("_tile")
		if tiles is Dictionary:
			for g in (tiles as Dictionary):
				if not (g is Vector2i):
					continue
				h = int((h ^ hash(g)) * 16777619) & 0x7fffffff
				h = int((h ^ int((tiles as Dictionary)[g])) * 16777619) & 0x7fffffff
	if is_inside_tree():
		var sudah: Dictionary = {}
		for nama in KELOMPOK_PERABOT:
			for nod in get_tree().get_nodes_in_group(nama):
				if not is_instance_valid(nod) or not (nod is Node2D) or nod.is_queued_for_deletion():
					continue
				var id: int = nod.get_instance_id()
				if sudah.has(id):
					continue
				sudah[id] = true
				var t: Transform2D = (nod as Node2D).global_transform
				h = int((h ^ id) * 16777619) & 0x7fffffff
				for v in [t.origin.x, t.origin.y, t.x.x, t.x.y, t.y.x, t.y.y]:
					h = int((h ^ int(round(float(v) * 100.0))) * 16777619) & 0x7fffffff
	return "h%d" % h

func _cari_build_grid() -> Node:
	if not is_inside_tree():
		return null
	var bg := get_tree().get_first_node_in_group("BuildGrid")
	if bg != null:
		return bg
	if _ibu != null and is_instance_valid(_ibu) and _ibu.get_parent() != null:
		return _ibu.get_parent().get_node_or_null("BuildGrid")
	return null


func _bina_ulang() -> void:
	_floor.clear()
	_dinding.clear()
	_pintu.clear()
	_perabot.clear()
	var bg: Node = _cari_build_grid()
	if bg != null:
		var tiles = bg.get("_tile")
		if tiles is Dictionary:
			for g in (tiles as Dictionary):
				if not (g is Vector2i):
					continue
				var jenis: int = int((tiles as Dictionary)[g])
				if jenis == JENIS_LANTAI:
					_floor[g] = true
				elif jenis == JENIS_DINDING:
					_dinding[g] = true
				elif jenis == JENIS_PINTU:
					_pintu[g] = true
	_kumpul_perabot()
	var peta_lama: Dictionary = _peta_boleh
	var baru_statik: Dictionary = {}
	var reg: Rect2i = _astar.region
	for gy in range(reg.position.y, reg.end.y):
		for gx in range(reg.position.x, reg.end.x):
			var t := Vector2i(gx, gy)
			if _boleh_lalu_mentah(t):
				baru_statik[t] = true
	_statik_boleh = baru_statik
	_peta_boleh = _statik_boleh.duplicate()
	# Sel A* diselaraskan sekali untuk perubahan statik; perubahan dinamik
	# selepas ini hanya menyentuh sel yang berubah.
	for gy in range(reg.position.y, reg.end.y):
		for gx in range(reg.position.x, reg.end.x):
			var t2 := Vector2i(gx, gy)
			_astar.set_point_solid(t2, not _peta_boleh.has(t2))
	_dinamik_solid = {}
	_frame_dinamik = -1
	_kemas_dinamik(true, true)
	if _peta_berbeza(peta_lama, _peta_boleh):
		_versi_dinamik += 1
		grid_berubah.emit(_versi_dinamik)


func _peta_berbeza(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return true
	for t in a:
		if not b.has(t):
			return true
	return false


## Halangan dinamik: badan fizik (pemain, mob, perabot) di atas asteroid.
## Dibaca semula pada kadar terkawal; peta boleh lalu dan A* hanya dikemas
## kini untuk sel yang berubah.
func _kemas_dinamik(paksa: bool = false, senyap: bool = false) -> void:
	_sedia_grid()
	if not _sedia:
		return
	var frame: int = Engine.get_physics_frames()
	if not paksa:
		if frame == _frame_dinamik:
			return
		var kini := Time.get_ticks_msec()
		if _ms_dinamik_akhir > 0 and kini - _ms_dinamik_akhir < SELANG_DINAMIK_MS:
			return
		_ms_dinamik_akhir = kini
	else:
		_ms_dinamik_akhir = Time.get_ticks_msec()
	_frame_dinamik = frame
	var baru_dinamik: Dictionary = {}
	var ruang: PhysicsDirectSpaceState2D = null
	if _ibu != null and is_instance_valid(_ibu) and _ibu.is_inside_tree():
		ruang = _ibu.get_world_2d().direct_space_state
	if ruang != null:
		var reg: Rect2i = _astar.region
		var kiri_atas: Vector2 = tengah_sel(reg.position) - Vector2(SEL, SEL) * 0.5
		var kanan_bawah: Vector2 = tengah_sel(reg.end - Vector2i.ONE) + Vector2(SEL, SEL) * 0.5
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
			if badan == null or not is_instance_valid(badan) or badan == _ibu:
				continue
			# Pemain tempatan (termasuk bot yang mengawal pemain sendiri) tidak
			# menyekat dirinya; pemain lain dan mob tetap menjadi halangan.
			if badan.is_in_group("Player") and bool(badan.get_meta("local", false)):
				continue
			var aabb: Rect2 = _aabb_keseluruhan(badan)
			if aabb.size.x <= 0.0 or aabb.size.y <= 0.0:
				continue
			var x0 := int(floor((aabb.position.x - JEJARI_AGEN) / SEL))
			var x1 := int(floor((aabb.end.x + JEJARI_AGEN) / SEL))
			var y0 := int(floor((aabb.position.y - JEJARI_AGEN) / SEL))
			var y1 := int(floor((aabb.end.y + JEJARI_AGEN) / SEL))
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var t := Vector2i(gx, gy)
					if not _astar.is_in_boundsv(t) or not _statik_boleh.has(t):
						continue
					var c: Vector2 = tengah_sel(t)
					var nx: float = clampf(c.x, aabb.position.x, aabb.end.x)
					var ny: float = clampf(c.y, aabb.position.y, aabb.end.y)
					if c.distance_to(Vector2(nx, ny)) <= JEJARI_AGEN:
						baru_dinamik[t] = true
	var berubah: bool = false
	# Sel yang tidak lagi disekat badan: pulihkan jika statik membenarkan.
	for t in _dinamik_solid:
		if not baru_dinamik.has(t) and _statik_boleh.has(t):
			_peta_boleh[t] = true
			_astar.set_point_solid(t, false)
			berubah = true
	# Sel yang kini disekat badan.
	for t in baru_dinamik:
		if not _dinamik_solid.has(t) and _peta_boleh.has(t):
			_peta_boleh.erase(t)
			_astar.set_point_solid(t, true)
			berubah = true
	_dinamik_solid = baru_dinamik
	if berubah and not senyap:
		_versi_dinamik += 1
		grid_berubah.emit(_versi_dinamik)

func _boleh_lalu_mentah(t: Vector2i) -> bool:
	var pusat: Vector2 = tengah_sel(t)
	if not _dalam_asteroid(pusat):
		return false
	if _dinding.has(t) or _pintu.has(t):
		return false
	if not _floor.has(t):
		return false
	if _perabot.has(t):
		return false
	return true


func _kumpul_perabot() -> void:
	if not is_inside_tree():
		return
	var sudah: Dictionary = {}
	for nama in KELOMPOK_PERABOT:
		for nod in get_tree().get_nodes_in_group(nama):
			if not is_instance_valid(nod) or not (nod is Node) or nod.is_queued_for_deletion():
				continue
			var id: int = nod.get_instance_id()
			if sudah.has(id):
				continue
			sudah[id] = true
			var aabb: Rect2 = _aabb_keseluruhan(nod)
			if aabb.size.x <= 0.0 or aabb.size.y <= 0.0:
				continue
			var x0 := int(floor(aabb.position.x / SEL))
			var x1 := int(floor(aabb.end.x / SEL))
			var y0 := int(floor(aabb.position.y / SEL))
			var y1 := int(floor(aabb.end.y / SEL))
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var t := Vector2i(gx, gy)
					if not _astar.is_in_boundsv(t):
						continue
					if not _dalam_asteroid(tengah_sel(t)):
						continue
					var sel_rect := Rect2(Vector2(t) * SEL, Vector2(SEL, SEL))
					if sel_rect.intersects(aabb):
						_perabot[t] = true


func _aabb_keseluruhan(nod: Node) -> Rect2:
	var acc: Array = [Vector2(INF, INF), Vector2(-INF, -INF), false]
	_kumpul_bentuk(nod, acc)
	if not bool(acc[2]):
		return Rect2()
	var min_p: Vector2 = acc[0]
	var max_p: Vector2 = acc[1]
	return Rect2(min_p, max_p - min_p)


func _kumpul_bentuk(nod: Node, acc: Array) -> void:
	if nod is CollisionShape2D:
		var cs := nod as CollisionShape2D
		if not cs.disabled and cs.shape != null:
			var r: Rect2 = cs.shape.get_rect()
			for sudut in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var wp: Vector2 = cs.global_transform * sudut
				if wp.x < acc[0].x:
					acc[0].x = wp.x
				if wp.y < acc[0].y:
					acc[0].y = wp.y
				if wp.x > acc[1].x:
					acc[1].x = wp.x
				if wp.y > acc[1].y:
					acc[1].y = wp.y
				acc[2] = true
	elif nod is CollisionPolygon2D:
		var cp := nod as CollisionPolygon2D
		if not cp.disabled and cp.polygon.size() >= 3:
			for p in cp.polygon:
				var wp: Vector2 = cp.global_transform * p
				if wp.x < acc[0].x:
					acc[0].x = wp.x
				if wp.y < acc[0].y:
					acc[0].y = wp.y
				if wp.x > acc[1].x:
					acc[1].x = wp.x
				if wp.y > acc[1].y:
					acc[1].y = wp.y
				acc[2] = true
	for anak in nod.get_children():
		_kumpul_bentuk(anak, acc)


# ---- PEMBANTU SEL ----

func _dalam_asteroid(pos_dunia: Vector2) -> bool:
	if _poligon_dalam_dunia.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(pos_dunia, _poligon_dalam_dunia)


func _dalam_batu(pos_dunia: Vector2) -> bool:
	if _poligon_luar_dunia.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(pos_dunia, _poligon_luar_dunia)


func _sel_terdekat_bebas(t: Vector2i) -> Variant:
	if _astar.is_in_boundsv(t) and _peta_boleh.has(t):
		return t
	for r in range(1, CARI_SEL_MAKS + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nb := Vector2i(t.x + dx, t.y + dy)
				if _astar.is_in_boundsv(nb) and _peta_boleh.has(nb):
					return nb
	return null
