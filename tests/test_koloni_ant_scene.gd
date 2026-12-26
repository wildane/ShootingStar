extends Node2D

## Ujian migrasi Koloni Ant ke dalam koloni_ant.tscn:
## - Poligon pulau dalam Tanah.polygon / Tepi / TepiGlow sama dengan formula
##   lama (jejari 1500, 72 sisi, ketebalan 26); posisi dalam level_3 kekal.
## - Hiasan (40: 12 Akar, 12 Batu, 16 Kulat, seed 20261222) dan telur (4)
##   dibaca dari scene, sama dengan susunan seed lama, termasuk metadata.
## - Tiada pendua; _ready() tidak menjana semula hiasan/telur.
## - Gerak akar (KoloniAnt) ikut gerakkan hiasan, telur dan halangan grid.
## - Grid navigasi baca halangan statik daripada node scene (47 halangan,
##   set sel sama seperti sebelum migrasi: 15357 sel).
## - Semut (6 worker, 2 soldier) kekal dalam kod, lahir dan respawn.
## - MP: klien tiada semut tempatan, server ada semut; ambient kekal.

const KOLONI := preload("res://scene/biome/koloni_ant/koloni_ant.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const JEJARI: float = 1500.0
const SISI: int = 72
const KETEBALAN: float = 26.0
const BENIH_HIASAN: int = 20261222
const JARAK_GRID: float = 96.0
const TOL: float = 0.001
const POS_LEVEL := Vector2(2262.0, 2307.0)
const SEL_STATIK_LAMA: int = 15357

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _poligon_lama() -> Array:
	var luar := PackedVector2Array()
	var dalam := PackedVector2Array()
	var n: int = maxi(24, SISI)
	var r_dasar: float = maxf(JEJARI, 1.0)
	for i in range(n):
		var sudut: float = TAU * float(i) / float(n)
		var gerigi: float = 0.03 if (i % 2 == 0) else -0.03
		var r: float = r_dasar * (1.0 \
			+ 0.09 * sin(sudut * 5.0 + 0.5) \
			+ 0.05 * cos(sudut * 8.0 + 1.2) \
			+ 0.035 * sin(sudut * 15.0) \
			+ gerigi)
		r = maxf(r, r_dasar * 0.82)
		var r_dalam: float = maxf(r - KETEBALAN, r_dasar * 0.15)
		var arah := Vector2(cos(sudut), sin(sudut))
		luar.append(arah * r)
		dalam.append(arah * r_dalam)
	return [luar, dalam]


func _poligon_sama(a: PackedVector2Array, b: PackedVector2Array, tol: float = TOL) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i].distance_to(b[i]) > tol:
			return false
	return true


func _jarak_ke_tepi(pos: Vector2, poly: PackedVector2Array) -> float:
	var min_j: float = INF
	var n: int = poly.size()
	for i in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var ab: Vector2 = b - a
		var t: float = clampf((pos - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d: float = pos.distance_to(a + ab * t)
		if d < min_j:
			min_j = d
	return min_j


func _hiasan_lama(dalam: PackedVector2Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = BENIH_HIASAN
	var senarai: Array[Vector2] = []
	var kira: int = int(ceil(1300.0 / JARAK_GRID)) + 1
	for gy in range(-kira, kira + 1):
		for gx in range(-kira, kira + 1):
			var titik := Vector2(float(gx), float(gy)) * JARAK_GRID
			if titik.length() < 420.0:
				continue
			if titik.length() > 1300.0:
				continue
			if not Geometry2D.is_point_in_polygon(titik, dalam):
				continue
			if _jarak_ke_tepi(titik, dalam) < 96.0:
				continue
			senarai.append(titik)
	for i in range(senarai.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2 = senarai[i]
		senarai[i] = senarai[j]
		senarai[j] = tmp
	var hasil: Array = []
	var guna: int = 0
	var spes: Array = [
		["Akar", 12, 0.22, 0.32, 119.0, "res://assets/koloni_ant/hiasan_akar.png"],
		["Batu", 12, 0.24, 0.36, 92.0, "res://assets/koloni_ant/hiasan_batu.png"],
		["Kulat", 16, 0.22, 0.40, 96.0, "res://assets/koloni_ant/hiasan_kulat.png"],
	]
	for s in spes:
		var berjaya: int = 0
		while berjaya < int(s[1]) and guna < senarai.size():
			var tapak: Vector2 = senarai[guna]
			guna += 1
			var rot: float = rng.randf_range(-0.6, 0.6)
			var sk: float = rng.randf_range(float(s[2]), float(s[3]))
			hasil.append({
				"nama": "%s%02d" % [str(s[0]), berjaya + 1],
				"pos": tapak, "rot": rot, "skala": Vector2(sk, sk),
				"tex": str(s[5]), "jejari": float(s[4]),
				"grid": Vector2i(roundi(tapak.x / JARAK_GRID), roundi(tapak.y / JARAK_GRID)),
			})
			berjaya += 1
	return hasil


func _kira_semut(ibu: Node, jenis: String = "") -> int:
	var bil: int = 0
	for n in get_tree().get_nodes_in_group("SemutAnt"):
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if not ibu.is_ancestor_of(n):
			continue
		if jenis != "" and str(n.get("jenis_semut")) != jenis:
			continue
		bil += 1
	return bil


func _semua_anak_berawalan(ibu: Node, awalan: String) -> Array:
	var hasil: Array = []
	for n in get_tree().get_nodes_in_group("SemutAnt"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and ibu.is_ancestor_of(n) \
				and str(n.name).begins_with(awalan):
			hasil.append(n)
	return hasil


func _semak_hiasan_scene(ibu: Node, jangka: Array, tag: String) -> void:
	var h := ibu.get_node_or_null("HiasanKoloniAnt")
	_semak(h != null and h.get_child_count() == jangka.size(),
		"%s: HiasanKoloniAnt ada %d anak dalam scene (%d)" % [tag, jangka.size(), h.get_child_count() if h else -1])
	if h == null or h.get_child_count() != jangka.size():
		return
	var sama: bool = true
	for i in range(jangka.size()):
		var sp := h.get_child(i) as Sprite2D
		var e: Dictionary = jangka[i]
		if sp == null or str(sp.name) != str(e["nama"]) \
				or sp.position.distance_to(e["pos"]) > 1e-4 \
				or absf(sp.rotation - float(e["rot"])) > 1e-5 \
				or sp.scale.distance_to(e["skala"]) > 1e-5:
			sama = false
			break
		if sp.texture == null or sp.texture.resource_path != str(e["tex"]):
			sama = false
			break
		if not sp.has_meta("jejari_halangan") or not is_equal_approx(float(sp.get_meta("jejari_halangan")), float(e["jejari"])):
			sama = false
			break
		if not sp.has_meta("grid_sel_hiasan") or sp.get_meta("grid_sel_hiasan") != e["grid"]:
			sama = false
			break
	_semak(sama, "%s: semua 40 hiasan sama tepat dengan susunan seed lama (pos/rot/skala/tekstur/meta)" % tag)
	var t := ibu.get_node_or_null("TelurSemut")
	var pos_telur: Array = [Vector2(-192, -192), Vector2(-96, -192), Vector2(-192, -96), Vector2(-96, -96)]
	var rot_telur: Array = [-0.12, 0.10, 0.04, -0.20]
	var skala_telur: Array = [0.26, 0.22, 0.24, 0.20]
	var telur_ok: bool = t != null and t.get_child_count() == 4
	if telur_ok:
		for i in range(4):
			var sp := t.get_child(i) as Sprite2D
			if sp == null or sp.name != "Telur%02d" % (i + 1) \
					or sp.position.distance_to(pos_telur[i]) > 0.001 \
					or absf(sp.rotation - float(rot_telur[i])) > 0.0001 \
					or absf(sp.scale.x - float(skala_telur[i])) > 0.0001 \
					or sp.texture == null or sp.texture.resource_path != "res://assets/koloni_ant/telur_semut.png" \
					or not sp.has_meta("jejari_halangan") \
					or not is_equal_approx(float(sp.get_meta("jejari_halangan")), 86.0):
				telur_ok = false
				break
	_semak(telur_ok, "%s: 4 telur sama dengan susunan lama dan ada metadata" % tag)


func _semak_halangan_grid(koloni: Node2D, h: Node, t: Node) -> void:
	var grid: Node = koloni.call("grid_navigasi")
	var hs: Array = grid.get("_halangan_statik") if grid != null else []
	var jangka: Array = []
	for c in h.get_children():
		if c is Sprite2D and c.has_meta("jejari_halangan"):
			var sp := c as Sprite2D
			jangka.append({
				"pos": sp.global_position,
				"jejari": float(sp.get_meta("jejari_halangan")) * maxf(absf(sp.scale.x), absf(sp.scale.y)),
			})
	for c in t.get_children():
		if c is Sprite2D and c.has_meta("jejari_halangan"):
			var sp := c as Sprite2D
			jangka.append({
				"pos": sp.global_position,
				"jejari": float(sp.get_meta("jejari_halangan")) * maxf(absf(sp.scale.x), absf(sp.scale.y)),
			})
	for nama in ["Sarang", "PintuTerowong1", "PintuTerowong2"]:
		var nod := koloni.get_node(nama) as Node2D
		jangka.append({
			"pos": nod.global_position,
			"jejari": float(nod.get_meta("jejari_halangan")),
		})
	var sama: bool = hs.size() == jangka.size() and jangka.size() == 47
	if sama:
		for i in range(jangka.size()):
			var a: Dictionary = hs[i]
			var b: Dictionary = jangka[i]
			if (a["pos"] as Vector2).distance_to(b["pos"]) > 0.001 \
					or absf(float(a["jejari"]) - float(b["jejari"])) > 0.001:
				sama = false
				break
	_semak(sama, "grid: 47 halangan statik sama dengan node scene, tiada kiraan dua kali (%d)" % hs.size())


func _jalan() -> void:
	var lama: Array = _poligon_lama()
	var luar_lama: PackedVector2Array = lama[0]
	var dalam_lama: PackedVector2Array = lama[1]
	var hiasan_jangka: Array = _hiasan_lama(dalam_lama)

	# --- 1) Scene mentah: poligon, hiasan, telur, Patch* dan tiada semut ---
	var mentah := KOLONI.instantiate()
	var tanah_m := mentah.get_node_or_null("Tanah") as Polygon2D
	var tepi_m := mentah.get_node_or_null("Tepi") as Line2D
	var glow_m := mentah.get_node_or_null("TepiGlow") as Line2D
	_semak(tanah_m != null and tanah_m.polygon.size() == SISI and _poligon_sama(tanah_m.polygon, luar_lama),
		"1: Tanah.polygon dalam scene 72 titik sama dengan formula lama")
	_semak(tepi_m != null and glow_m != null
		and _poligon_sama(tepi_m.points, luar_lama) and _poligon_sama(glow_m.points, luar_lama)
		and tepi_m.width == 4.0 and glow_m.width == 18.0,
		"2: Tepi dan TepiGlow dalam scene sama dengan poligon lama")
	var patch_ok: bool = true
	for i in range(1, 13):
		var p := mentah.get_node_or_null("Patch%02d" % i) as Polygon2D
		if p == null or p.polygon.size() < 3:
			patch_ok = false
	_semak(patch_ok and mentah.get_node_or_null("Sarang") != null
		and mentah.get_node_or_null("PintuTerowong1") != null
		and mentah.get_node_or_null("PintuTerowong2") != null,
		"3: 12 Patch* sedia ada dan Sarang/Pintu dikekalkan")
	_semak_hiasan_scene(mentah, hiasan_jangka, "scene")
	var ada_semut_mentah: bool = false
	for c in mentah.get_children():
		if c.is_in_group("SemutAnt") or c is CharacterBody2D:
			ada_semut_mentah = true
	_semak(not ada_semut_mentah, "4: tiada semut disimpan dalam scene")
	mentah.free()

	# --- 2) Level_3: posisi dan bentuk pulau tidak berubah ---
	var level := LEVEL_SCENE.instantiate()
	var k_level := level.get_node_or_null("KoloniAnt") as Node2D
	_semak(k_level != null and k_level.position.is_equal_approx(POS_LEVEL)
		and is_equal_approx(float(k_level.get("jejari")), JEJARI)
		and int(k_level.get("bilangan_sisi")) == SISI,
		"5: KoloniAnt dalam level_3 kekal di (2262, 2307) dengan jejari/sisi sama")
	var tanah_l := k_level.get_node_or_null("Tanah") as Polygon2D if k_level != null else null
	_semak(tanah_l != null and _poligon_sama(tanah_l.polygon, luar_lama),
		"6: poligon KoloniAnt dalam level_3 sama dengan formula lama")
	level.free()

	# --- 3) Runtime SP: baca scene, tiada pendua, semut lahir dan respawn ---
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0
	var k := KOLONI.instantiate() as Node2D
	k.set("masa_respawn_semut", 0.15)
	add_child(k)
	await _tunggu(120)
	var pol: PackedVector2Array = k.get("_poligon")
	var dalam: PackedVector2Array = k.get("_poligon_dalam")
	_semak(_poligon_sama(pol, luar_lama) and _poligon_sama(dalam, dalam_lama),
		"7: _poligon dan _poligon_dalam runtime sama dengan formula lama")
	_semak(k.get_node_or_null("HiasanKoloniAnt") != null and k.get_node_or_null("TelurSemut") != null
		and k.get_node_or_null("HiasanKoloniAnt2") == null and k.get_node_or_null("TelurSemut2") == null,
		"8: hiasan dan telur dibaca dari scene tanpa nod pendua")
	var h := k.get_node("HiasanKoloniAnt")
	var t := k.get_node("TelurSemut")
	_semak_hiasan_scene(k, hiasan_jangka, "runtime")
	var grid: Node = k.call("grid_navigasi")
	_semak(grid != null and grid.is_in_group("GridNavigasi") and grid.name == "GridNavigasi"
		and is_equal_approx(float(grid.get("SEL")), 16.0),
		"9: GridNavigasi daripada scene wujud (16px, group GridNavigasi)")
	_semak_halangan_grid(k, h, t)
	var ss: Dictionary = grid.get("_statik_solid")
	_semak(ss.size() == SEL_STATIK_LAMA,
		"10: set sel statik grid sama seperti sebelum migrasi (%d)" % ss.size())
	_semak(grid.tersekat_titik((h.get_node("Akar01") as Node2D).global_position)
		and grid.tersekat_titik((t.get_node("Telur01") as Node2D).global_position)
		and not grid.tersekat_titik(Vector2(9000.0, 9000.0))
		and not bool(grid.get("_astar").is_point_solid(Vector2i(3, 3))),
		"11: grid menyekat hiasan/telur dan sel luar pulau; sel bebas kekal boleh lalu")

	_semak(_kira_semut(k, "worker") == 6 and _kira_semut(k, "soldier") == 2,
		"12: semut lahir ikut kod: 6 worker + 2 soldier")
	var nama_benih_ok: bool = true
	for n in _semua_anak_berawalan(k, "SemutWorker"):
		var idx: int = int(str(n.name).trim_prefix("SemutWorker"))
		if int(n.get("benih")) != idx * 17 + 11:
			nama_benih_ok = false
	for n in _semua_anak_berawalan(k, "SemutSoldier"):
		var idx: int = int(str(n.name).trim_prefix("SemutSoldier"))
		if int(n.get("benih")) != idx * 17 + 101:
			nama_benih_ok = false
	_semak(nama_benih_ok, "13: nama dan benih semut kekal seperti asal")
	var target := _semua_anak_berawalan(k, "SemutWorker")[0] as Node2D
	target.call("take_damage", 99.0)
	await _tunggu(900)
	_semak(_kira_semut(k, "worker") == 6 and _kira_semut(k, "soldier") == 2,
		"14: semut mati hidup semula ikut respawn (6 worker + 2 soldier)")

	# Ambient kekal dan ikut pemain tempatan.
	var amb := k.get_node_or_null("AmbientKoloniAnt") as AudioStreamPlayer
	var p_amb := Node2D.new()
	p_amb.add_to_group("Player")
	p_amb.set_meta("local", true)
	add_child(p_amb)
	p_amb.global_position = k.global_position
	for i in range(4):
		k.call("_proses_ambient", 0.5)
	_semak(amb != null and amb.stream != null and amb.playing and amb.volume_db > -40.0,
		"15: ambient pulau masih berfungsi (%.1f dB)" % (amb.volume_db if amb != null else -999.0))
	p_amb.queue_free()
	await _tunggu(30)
	k.queue_free()
	await _tunggu(80)

	# --- 4) Gerak akar: posisi local sama, dunia dan halangan grid ikut ---
	var k2 := KOLONI.instantiate() as Node2D
	k2.position = POS_LEVEL
	add_child(k2)
	await _tunggu(120)
	var h2 := k2.get_node("HiasanKoloniAnt")
	var t2 := k2.get_node("TelurSemut")
	var ikut: bool = true
	for i in range(hiasan_jangka.size()):
		var sp := h2.get_child(i) as Sprite2D
		var e: Dictionary = hiasan_jangka[i]
		if sp.position.distance_to(e["pos"]) > 0.001 \
				or sp.global_position.distance_to(POS_LEVEL + (e["pos"] as Vector2)) > 0.001:
			ikut = false
			break
	_semak(ikut and (t2.get_node("Telur01") as Node2D).global_position.is_equal_approx(POS_LEVEL + Vector2(-192, -192)),
		"16: gerak akar KoloniAnt ikut gerakkan hiasan dan telur (pos local kekal)")
	_semak_halangan_grid(k2, h2, t2)
	var grid2: Node = k2.call("grid_navigasi")
	_semak(_poligon_sama(grid2.get("_poligon") as PackedVector2Array, dalam_lama)
		and bool(grid2.call("_dalam_pulau_dunia", k2.global_position))
		and bool(grid2.call("tersekat_titik", (h2.get_node("Akar01") as Node2D).global_position)),
		"17: GridNavigasi ikut posisi akar dan masih menyekat hiasan di dunia")
	_semak(_kira_semut(k2) == 8, "18: semut lahir dalam kawasan akar yang digerakkan (%d)" % _kira_semut(k2))
	k2.queue_free()
	await _tunggu(80)

	# --- 5) MP klien tiada semut; server ada semut; ambient server tiada ---
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0
	var k_klien := KOLONI.instantiate() as Node2D
	add_child(k_klien)
	await _tunggu(100)
	_semak(bool(k_klien.call("_klien_mp")) and _kira_semut(k_klien) == 0
		and k_klien.get_node("HiasanKoloniAnt").get_child_count() == 40
		and k_klien.get_node("TelurSemut").get_child_count() == 4
		and k_klien.get_node_or_null("GridNavigasi") != null,
		"19: klien MP tiada semut tempatan tetapi hiasan/telur/grid masih ada")
	k_klien.queue_free()
	await _tunggu(60)
	NetworkManager.aktif = true
	NetworkManager.mod_server = true
	var k_server := KOLONI.instantiate() as Node2D
	add_child(k_server)
	await _tunggu(100)
	_semak(_kira_semut(k_server, "worker") == 6 and _kira_semut(k_server, "soldier") == 2
		and k_server.get_node_or_null("AmbientKoloniAnt") == null
		and k_server.get_node("HiasanKoloniAnt").get_child_count() == 40
		and k_server.get_node_or_null("HiasanKoloniAnt2") == null,
		"20: server MP ada 8 semut, tiada pendua hiasan dan tiada ambient tempatan")
	k_server.queue_free()
	await _tunggu(60)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0

	# --- 6) Scene boleh dilaras: tukar poligon, gerak/buang/tambah hiasan ---
	var k3 := KOLONI.instantiate() as Node2D
	var tanah3 := k3.get_node("Tanah") as Polygon2D
	var empat_segi := PackedVector2Array([
		Vector2(-600, -600), Vector2(600, -600), Vector2(600, 600), Vector2(-600, 600),
	])
	tanah3.polygon = empat_segi
	var h3 := k3.get_node("HiasanKoloniAnt")
	var akar1 := h3.get_node("Akar01") as Sprite2D
	var pos_baru := Vector2(288, 1152) + Vector2(96, 0)
	akar1.position = pos_baru
	var kulat16 := h3.get_node("Kulat16") as Sprite2D
	var pos_kulat_dibuang := kulat16.position
	kulat16.free()
	var tambahan := Sprite2D.new()
	tambahan.name = "HiasanTambahan"
	tambahan.texture = (h3.get_node("Akar01") as Sprite2D).texture
	tambahan.position = Vector2(480, 480)
	tambahan.scale = Vector2(0.25, 0.25)
	tambahan.set_meta("jejari_halangan", 50.0)
	tambahan.set_meta("grid_sel_hiasan", Vector2i(5, 5))
	h3.add_child(tambahan)
	add_child(k3)
	await _tunggu(100)
	var pol3: PackedVector2Array = k3.get("_poligon")
	var dalam3: PackedVector2Array = k3.get("_poligon_dalam")
	var r_kotak: float = 600.0 * sqrt(2.0)
	var nisbah: float = maxf(r_kotak - KETEBALAN, JEJARI * 0.15) / r_kotak
	var dalam_jangka := PackedVector2Array([
		Vector2(-600, -600) * nisbah, Vector2(600, -600) * nisbah,
		Vector2(600, 600) * nisbah, Vector2(-600, 600) * nisbah,
	])
	_semak(pol3 == empat_segi and _poligon_sama(dalam3, dalam_jangka),
		"21: _ready() guna poligon scene yang diedit dan kira kawasan bina daripadanya")
	_semak(h3.get_child_count() == 40 and h3.get_node_or_null("Kulat16") == null
		and (h3.get_node("Akar01") as Sprite2D).position.is_equal_approx(pos_baru)
		and h3.get_node_or_null("HiasanTambahan") != null,
		"22: hiasan yang digerak/dibuang/ditambah dalam scene dikekalkan (tiada jana semula)")
	var grid3: Node = k3.call("grid_navigasi")
	var hs3: Array = grid3.get("_halangan_statik")
	var jumpa_tambahan: bool = false
	var jumpa_lama_dibuang: bool = true
	for entry in hs3:
		var p: Vector2 = entry["pos"]
		if p.distance_to((tambahan as Node2D).global_position) < 0.01 \
				and is_equal_approx(float(entry["jejari"]), 50.0 * 0.25):
			jumpa_tambahan = true
		if p.distance_to(k3.global_position + pos_kulat_dibuang) < 0.01 \
				and is_equal_approx(float(entry["jejari"]), 96.0 * 0.25669676):
			jumpa_lama_dibuang = false
	_semak(jumpa_tambahan and jumpa_lama_dibuang and hs3.size() == 47,
		"23: grid baca halangan daripada node scene yang diedit (%d halangan)" % hs3.size())
	k3.queue_free()
	await _tunggu(60)

	_semak(lulus, "semua ujian migrasi Koloni Ant lulus")
	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
