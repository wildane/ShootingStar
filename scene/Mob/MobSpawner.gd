@tool
extends Area2D

@export_group("Spawner Settings")
@export var mob_scene: PackedScene 
@export var spawn_radius: float = 300.0:
	set(value):
		spawn_radius = value
		recalculate_min_max()
		update_editor_collision()
		queue_redraw()

# Boleh laras masa respawn (dalam saat) terus dari Inspector untuk setiap spawner
@export var respawn_time: float = 300.0 

@export_group("Laras Pembahagi (Formula)")
@export_range(1.0, 500.0, 0.5) var min_divider: float = 60.0:
	set(value):
		min_divider = value
		recalculate_min_max()

@export_range(1.0, 500.0, 0.5) var max_divider: float = 25.0:
	set(value):
		max_divider = value
		recalculate_min_max()

@export_group("Anggaran Bilangan Mob (Auto)")
@export var min_mobs: int = 1
@export var max_mobs: int = 3

@export var spawner_id: String = "spawner_1" 

@export_group("Had Kawasan Spawn")
## Polygon kawasan spawn (koordinat local kepada spawner). Ikut bergerak bila
## node spawner digerakkan. Jika ada polygon sah, ia diutamakan daripada
## kawasan_spawn Rect2 dan bulatan spawn_radius.
@export var kawasan_polygon: Array[PackedVector2Array] = []:
	set(value):
		kawasan_polygon = value
		_poly_diubah_inspektor = true
		queue_redraw()
## Jika tidak kosong, titik spawn mesti berada dalam salah satu Rect2 (koordinat
## dunia). Untuk HuskLurker kosong, kawasan lalai husk digunakan.
@export var kawasan_spawn: Array[Rect2] = []:
	set(value):
		kawasan_spawn = value
		queue_redraw()

@export_group("Penapis Spawn")
# Jarak minimum daripada pemain supaya mob tidak muncul terus di atas pemain.
@export var jarak_selamat_pemain: float = 120.0
# Kekal untuk keserasian scene/skrip lama; jarak sesama mob kini dikira
# daripada jejari collider sebenar kedua-dua mob + 8 px.
@export var jarak_selamat_mob: float = 32.0
# Dikira daripada CollisionShape2D mob_scene (jejari terbesar + 4 px) dalam
# _kemas_jejari_kolider(); bukan lagi nombor tetap 14 px.
var jejari_kolider_mob: float = 0.0
var _scene_jejari: PackedScene = null
@export_range(1, 200, 1) var cubaan_spawn: int = 60

const LALUAN_SCENE_HUSK: String = "res://scene/Mob/HuskLurker/HuskLurker.tscn"
## Kawasan dalam base yang dibenarkan untuk husk (dalam line merah): bilik
## atas, lorong tengah dan bilik bawah. Pintu masuk dan luar line merah tidak.
const KAWASAN_HUSK_LALAI: Array[Rect2] = [
	Rect2(-285.0, -1370.0, 570.0, 125.0),
	Rect2(-95.0, -1235.0, 120.0, 680.0),
	Rect2(-290.0, -440.0, 560.0, 120.0),
]
const JARAK_MIN_HUSK_PEMAIN: float = 50.0

var target_count: int = 0
var is_loaded_from_save: bool = false 

# Editor sahaja: pemegang titik polygon (Marker2D) untuk drag dalam 2D editor.
# Tidak di-save ke scene dan tidak wujud masa runtime.
var _marker_polygon: Array = []
var _poly_diubah_inspektor: bool = false

@onready var container: Node = $Container

func _ready() -> void:
	recalculate_min_max()
	update_editor_collision()
	_kemas_jejari_kolider()
	
	if Engine.is_editor_hint():
		_kemas_marker_polygon()
		return
		
	if spawner_id == "" or spawner_id == "spawner_1":
		spawner_id = name
		
	await get_tree().process_frame

	# Klien multiplayer: musuh diurus oleh server, bukan spawner tempatan.
	if NetworkManager.aktif and not NetworkManager.mod_server:
		return

	if not is_loaded_from_save:
		target_count = randi_range(min_mobs, max_mobs)
		for i in range(target_count):
			spawn_mob()

func _process(_delta: float) -> void:
	# Editor sahaja: selaraskan titik Marker2D dengan kawasan_polygon dan
	# lukis semula bentuk. Tiada logik spawn, save atau MP di sini.
	if Engine.is_editor_hint():
		_kemas_marker_polygon()
		queue_redraw()

# --- Editor sahaja: titik polygon boleh di-drag dalam 2D editor ---

func _struktur_polygon_sama() -> bool:
	if _marker_polygon.size() != kawasan_polygon.size():
		return false
	for i in kawasan_polygon.size():
		if (_marker_polygon[i] as Array).size() != kawasan_polygon[i].size():
			return false
	return true

func _bersih_marker_polygon() -> void:
	for senarai in _marker_polygon:
		for m in senarai:
			if is_instance_valid(m):
				m.queue_free()
	_marker_polygon.clear()

func _bina_marker_polygon() -> void:
	_bersih_marker_polygon()
	for i in kawasan_polygon.size():
		var senarai: Array = []
		for j in kawasan_polygon[i].size():
			var m := Marker2D.new()
			m.name = "TitikPoligon_%d_%d" % [i, j]
			m.gizmo_extents = 8.0
			m.position = kawasan_polygon[i][j]
			# Owner null: hanya pemegang editor, tidak disimpan ke scene.
			add_child(m, false, Node.INTERNAL_MODE_DISABLED)
			senarai.append(m)
		_marker_polygon.append(senarai)
	_poly_diubah_inspektor = false

func _kemas_marker_polygon() -> void:
	if not _struktur_polygon_sama():
		_bina_marker_polygon()
		return
	if _poly_diubah_inspektor:
		for i in kawasan_polygon.size():
			for j in kawasan_polygon[i].size():
				(_marker_polygon[i][j] as Node2D).position = kawasan_polygon[i][j]
		_poly_diubah_inspektor = false
		return
	var berubah: bool = false
	for i in kawasan_polygon.size():
		var poly: PackedVector2Array = kawasan_polygon[i]
		for j in poly.size():
			var pos: Vector2 = (_marker_polygon[i][j] as Node2D).position
			if pos.distance_to(poly[j]) > 0.01:
				poly[j] = pos
				berubah = true
		if berubah:
			kawasan_polygon[i] = poly
	if berubah:
		_tanda_scene_kotor()
		queue_redraw()

func _tanda_scene_kotor() -> void:
	var akar := get_tree().edited_scene_root
	if akar == null:
		return
	if self != akar and not akar.is_ancestor_of(self):
		return
	var ei = Engine.get_singleton("EditorInterface")
	if ei != null and ei.has_method("mark_scene_as_unsaved"):
		ei.call("mark_scene_as_unsaved")

func recalculate_min_max() -> void:
	var safe_min_div = max(1.0, min_divider)
	var safe_max_div = max(1.0, max_divider)
	
	min_mobs = clampi(int(spawn_radius / safe_min_div), 1, 100)
	max_mobs = clampi(int(spawn_radius / safe_max_div), 3, 300)
	
	notify_property_list_changed()

func update_editor_collision() -> void:
	for child in get_children():
		if child is CollisionShape2D and child.shape is CircleShape2D:
			child.shape = child.shape.duplicate()
			child.shape.radius = spawn_radius

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var polygons: Array[PackedVector2Array] = kawasan_polygon_berkesan()
	if not polygons.is_empty():
		# Polygon kawasan spawn (koordinat local): garis oren dan isi lut sinar.
		var warna_poly_isi = Color(1.0, 0.45, 0.1, 0.16)
		var warna_poly_garis = Color(1.0, 0.5, 0.1, 0.95)
		for poly in polygons:
			var tutup := PackedVector2Array(poly)
			tutup.append(poly[0])
			var segi: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
			for i in range(0, segi.size() - 2, 3):
				draw_colored_polygon(PackedVector2Array([
					poly[segi[i]], poly[segi[i + 1]], poly[segi[i + 2]]]), warna_poly_isi)
			draw_polyline(tutup, warna_poly_garis, 3.0)
		return
	if _adalah_husk() and kawasan_spawn.is_empty():
		return
	if not kawasan_spawn.is_empty():
		# Rect2 kawasan spawn (koordinat dunia): garis hijau dan isi lut sinar.
		var warna_rect_isi = Color(0.2, 0.85, 0.45, 0.14)
		var warna_rect_garis = Color(0.2, 0.9, 0.5, 0.9)
		for r in kawasan_spawn:
			var rect_lokal := PackedVector2Array([
				to_local(r.position),
				to_local(Vector2(r.end.x, r.position.y)),
				to_local(r.end),
				to_local(Vector2(r.position.x, r.end.y)),
			])
			var tutup_rect := PackedVector2Array(rect_lokal)
			tutup_rect.append(rect_lokal[0])
			draw_colored_polygon(rect_lokal, warna_rect_isi)
			draw_polyline(tutup_rect, warna_rect_garis, 2.5)
		return
	# Bulatan asal hanya dipaparkan jika tiada polygon dan tiada Rect2.
	draw_circle(Vector2.ZERO, spawn_radius, Color(0.2, 0.6, 1.0, 0.15))
	draw_arc(Vector2.ZERO, spawn_radius, 0, TAU, 64, Color(0.2, 0.6, 1.0, 0.4), 2.0)

# Cari titik spawn yang sah: dalam kawasan/bulatan spawner, tidak bertindih
# dinding, tidak terlalu dekat pemain/robot/musuh lain. Pulangkan Vector2.INF
# kalau tiada ruang kosong (jangan spawn).
func _kemas_jejari_kolider() -> void:
	if mob_scene == _scene_jejari and jejari_kolider_mob > 0.0:
		return
	_scene_jejari = mob_scene
	jejari_kolider_mob = JenisMob.jejari_kolider_scene(mob_scene)

func cari_posisi_spawn() -> Vector2:
	_kemas_jejari_kolider()
	var polygons: Array[PackedVector2Array] = kawasan_polygon_berkesan()
	var kawasan: Array[Rect2] = kawasan_spawn_berkesan()
	for i in range(maxi(1, cubaan_spawn)):
		var calon: Vector2
		if not polygons.is_empty():
			# Polygon dalam koordinat local; tambah global_position untuk dunia.
			var calon_lokal: Vector2 = _pilih_titik_rawak_poligon(polygons)
			if not calon_lokal.is_finite():
				continue
			calon = global_position + calon_lokal
		elif not kawasan.is_empty():
			calon = _pilih_titik_rawak_kawasan(kawasan)
			if not calon.is_finite():
				break
		else:
			var random_angle = randf() * TAU
			# sqrt supaya taburan sekata dalam bulatan, bukan bertompok di tengah.
			var random_distance = sqrt(randf()) * spawn_radius
			calon = global_position + Vector2(cos(random_angle), sin(random_angle)) * random_distance
		if posisi_sah_untuk_mob(calon):
			return calon
	return Vector2.INF

## Polygon kawasan spawn yang sah (sekurang-kurangnya 3 titik).
func kawasan_polygon_berkesan() -> Array[PackedVector2Array]:
	var hasil: Array[PackedVector2Array] = []
	for poly in kawasan_polygon:
		if poly.size() >= 3:
			hasil.append(poly)
	return hasil

## Kawasan had Rect2 berkesan: tetapan export jika ada, atau kawasan husk
## lalai apabila mob_scene ialah HuskLurker.
func kawasan_spawn_berkesan() -> Array[Rect2]:
	if not kawasan_spawn.is_empty():
		return kawasan_spawn
	if _adalah_husk():
		return KAWASAN_HUSK_LALAI
	return []

func _adalah_husk() -> bool:
	return mob_scene != null and mob_scene.resource_path == LALUAN_SCENE_HUSK

func _pilih_titik_rawak_kawasan(kawasan: Array[Rect2]) -> Vector2:
	var jumlah_luas: float = 0.0
	for r in kawasan:
		jumlah_luas += maxf(r.size.x * r.size.y, 0.0)
	if jumlah_luas <= 0.0:
		return Vector2.INF
	var pilih: float = randf() * jumlah_luas
	var dipilih: Rect2 = kawasan[0]
	for r in kawasan:
		var luas: float = maxf(r.size.x * r.size.y, 0.0)
		if pilih <= luas:
			dipilih = r
			break
		pilih -= luas
	return Vector2(
		randf_range(dipilih.position.x, dipilih.end.x),
		randf_range(dipilih.position.y, dipilih.end.y))

func _luas_poligon(poly: PackedVector2Array) -> float:
	var luas: float = 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		luas += a.x * b.y - b.x * a.y
	return absf(luas) * 0.5

func _pilih_titik_rawak_poligon(polygons: Array[PackedVector2Array]) -> Vector2:
	var jumlah_luas: float = 0.0
	for poly in polygons:
		jumlah_luas += _luas_poligon(poly)
	if jumlah_luas <= 0.0:
		return Vector2.INF
	var pilih: float = randf() * jumlah_luas
	var dipilih: PackedVector2Array = polygons[0]
	for poly in polygons:
		var luas: float = _luas_poligon(poly)
		if pilih <= luas:
			dipilih = poly
			break
		pilih -= luas
	if _luas_poligon(dipilih) <= 0.0:
		return Vector2.INF
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	for p in dipilih:
		min_x = minf(min_x, p.x)
		min_y = minf(min_y, p.y)
		max_x = maxf(max_x, p.x)
		max_y = maxf(max_y, p.y)
	for _cubaan in range(64):
		var calon := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
		if Geometry2D.is_point_in_polygon(calon, dipilih):
			return calon
	return Vector2.INF

func _dalam_kawasan_spawn(titik: Vector2) -> bool:
	var polygons: Array[PackedVector2Array] = kawasan_polygon_berkesan()
	if not polygons.is_empty():
		# Polygon dalam koordinat local kepada spawner.
		var lokal: Vector2 = titik - global_position
		for poly in polygons:
			if Geometry2D.is_point_in_polygon(lokal, poly):
				return true
		return false
	var kawasan: Array[Rect2] = kawasan_spawn_berkesan()
	if kawasan.is_empty():
		return true
	for r in kawasan:
		if r.has_point(titik):
			return true
	return false

func _ada_pemain_terlalu_dekat(titik: Vector2, jarak_min: float) -> bool:
	if jarak_min <= 0.0:
		return false
	for nod in get_tree().get_nodes_in_group("Player"):
		if nod is Node2D and not nod.is_queued_for_deletion():
			if (nod as Node2D).global_position.distance_to(titik) <= jarak_min:
				return true
	return false

func posisi_sah_untuk_mob(titik: Vector2) -> bool:
	_kemas_jejari_kolider()
	if not _dalam_kawasan_spawn(titik):
		return false
	if terlalu_dekat_kumpulan(titik, "Player", jarak_selamat_pemain):
		return false
	if _adalah_husk() and _ada_pemain_terlalu_dekat(titik, JARAK_MIN_HUSK_PEMAIN):
		return false
	if JenisMob.terlalu_dekat_mob_lain(get_tree(), titik, jejari_kolider_mob):
		return false
	# Zon larangan spawn (contoh: dalam Space Factory). Jangan spawn di bawah
	# perabot, mesin atau dalam dinding kawasan itu.
	if ZonBinaan.bulatan_kena_zon(get_world_2d(), titik, jejari_kolider_mob):
		return false
	return not bertindih_dinding(titik)

func terlalu_dekat_kumpulan(titik: Vector2, kumpulan: String, jarak_min: float) -> bool:
	if jarak_min <= 0.0:
		return false
	for nod in get_tree().get_nodes_in_group(kumpulan):
		if nod is Node2D and not nod.is_queued_for_deletion():
			if (nod as Node2D).global_position.distance_to(titik) < jarak_min:
				return true
	return false

func bertindih_dinding(titik: Vector2) -> bool:
	_kemas_jejari_kolider()
	return JenisMob.bertindih_benda_pejal(get_world_2d(), titik, jejari_kolider_mob)

func spawn_mob() -> void:
	if not mob_scene: return

	var spawn_pos := cari_posisi_spawn()
	if not spawn_pos.is_finite():
		# Semua cubaan gagal (kawasan sesak). Jangan spawn dalam dinding;
		# cuba lagi sekejap lagi supaya kiraan mob tetap sampai target.
		_cuba_spawn_semula()
		return
	
	var mob = mob_scene.instantiate()
	
	container.add_child(mob)
	mob.global_position = spawn_pos
	
	# 🔥 KUNCI PEMBAIKAN 1: Menggunakan tree_exiting untuk mengesan detik awal kematian mob
	if not mob.tree_exiting.is_connected(_on_mob_destroyed):
		mob.tree_exiting.connect(_on_mob_destroyed)

func _cuba_spawn_semula() -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree() and container.get_child_count() < target_count:
		spawn_mob()

func _on_mob_destroyed() -> void:
	if Engine.is_editor_hint(): return
	
	# 🔥 KUNCI PEMBAIKAN 2: Tolak 1 secara manual merta agar hitungan RAM tepat semasa auto-save bertembung
	var current_count = max(0, container.get_child_count() - 1)
	
	# KEKAL LOGIK RESPOND KOD ASAL ANDA: Menjalankan pemasa respawn offline/online
	if current_count > 0:
		await get_tree().create_timer(respawn_time).timeout
		if is_inside_tree() and container.get_child_count() < target_count:
			spawn_mob()
	else:
		target_count = randi_range(min_mobs, max_mobs)
		for i in range(target_count):
			await get_tree().create_timer(respawn_time).timeout
			if is_inside_tree() and container.get_child_count() < target_count:
				spawn_mob()

# --- SAVE/LOAD + KIRAAN MASA OFFLINE MOB ---

func dapatkan_data_save() -> Dictionary:
	var positions: Array = []
	for mob in container.get_children():
		# 🔥 KUNCI PEMBAIKAN 3: Menapis keluar mob yang sedang mati/dipadam daripada fail JSON
		if is_instance_valid(mob) and not mob.is_queued_for_deletion() and mob.is_inside_tree():
			positions.append({"x": mob.global_position.x, "y": mob.global_position.y})
	
	return {
		"target_count": target_count,
		"mob_positions": positions,
		"waktu_simpanan": Time.get_unix_time_from_system()
	}

func muat_data_save(data: Dictionary) -> void:
	is_loaded_from_save = true
	
	# Bersihkan mob lama yang sedia ada dalam container
	for child in container.get_children():
		child.queue_free()
		
	var positions = data.get("mob_positions", [])
	
	# =========================================================================
	# 🔥 LOGIK PEMOTONGAN MOB BERLEBIHAN (TERKINI)
	# =========================================================================
	# Jika jumlah posisi yang di-load melebihi max_mobs semasa, potong posisi lebihan itu
	if positions.size() > max_mobs:
		print("Spawner [", spawner_id, "]: Mob tersimpan (", positions.size(), ") melebihi had max (", max_mobs, "). Memotong mob lebihan...")
		positions = positions.slice(0, max_mobs) # Ambil setakat had max sahaja
		
	# Laras juga target_count supaya tidak melebihi had max_mobs yang baru
	target_count = clampi(int(data.get("target_count", 0)), min_mobs, max_mobs)
	
	var jumlah_hidup = positions.size()
	
	# Spawn mob berdasarkan senarai posisi yang telah ditapis
	for pos_dict in positions:
		var global_pos = Vector2(pos_dict.get("x", 0.0), pos_dict.get("y", 0.0))
		if not mob_scene: continue
		# Buang posisi lama yang tersimpan dalam dinding (save versi lama).
		if not posisi_sah_untuk_mob(global_pos):
			var pos_ganti := cari_posisi_spawn()
			if not pos_ganti.is_finite():
				continue
			global_pos = pos_ganti
		var mob = mob_scene.instantiate()
		container.add_child(mob)
		mob.global_position = global_pos
		
		# 🔥 KUNCI PEMBAIKAN 4: Samakan tetapan isyarat semasa muat semula data simpanan
		if not mob.tree_exiting.is_connected(_on_mob_destroyed):
			mob.tree_exiting.connect(_on_mob_destroyed)
		
	# KIRAAN MASA OFFLINE UNTUK MOB
	if data.has("waktu_simpanan") and jumlah_hidup < target_count:
		var waktu_sekarang = Time.get_unix_time_from_system()
		var waktu_lepas = data.get("waktu_simpanan", waktu_sekarang)
		var beza_masa_saat = waktu_sekarang - waktu_lepas
		
		var kuota_respawn = int(beza_masa_saat / max(1.0, respawn_time))
		
		while container.get_child_count() < target_count and kuota_respawn > 0:
			spawn_mob()
			kuota_respawn -= 1
