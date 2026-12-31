extends RefCounted

## Resolver gate kongsi untuk semua modul bot.
## Satu tempat memilih gate sah (kumpulan "Pintu") mengikut kawasan semasa,
## jarak, dan destinasi; kemudian mengurus laluan masuk/keluar (klik Doorway,
## pintu binaan BuildGrid, atau posisi masuk asteroid). Tiada koordinat gate
## tetap; semua titik dikira daripada node/posisi sebenar.

var bot: Node
## Pintu/gate terakhir yang berjaya digunakan (contoh titik masuk asteroid).
var _pintu_terakhir: Dictionary = {}

func _init(b: Node) -> void:
	bot = b

# ---- RESOLVER GATE KONGSI ----

func _pos_bot() -> Vector2:
	if bot != null and is_instance_valid(bot) and bot._pemain != null and is_instance_valid(bot._pemain):
		return bot._pemain.global_position
	return Vector2.INF

## Kawasan fizikal bagi satu titik: "asteroid", "base" (base utama), atau "angkasa".
func kawasan_titik(c: Vector2) -> String:
	if c == Vector2.INF:
		return "angkasa"
	var nav = bot.get("bot_nav_storage") if bot != null else null
	if nav != null and is_instance_valid(nav):
		if nav.has_method("dalam_asteroid_fizik") and bool(nav.dalam_asteroid_fizik(c)):
			return "asteroid"
		if nav.has_method("dalam_base_fizikal") and bool(nav.dalam_base_fizikal(c)):
			return "base"
	if bot != null and is_instance_valid(bot) and bot.has_method("_di_base"):
		var ada_nav_base: bool = nav != null and is_instance_valid(nav) and nav.has_method("dalam_base_fizikal")
		if not ada_nav_base and bool(bot.call("_di_base")):
			return "base"
	return "angkasa"

func _kawasan_gate(g: Node2D) -> String:
	if g == null or not is_instance_valid(g):
		return ""
	if "kawasan" in g:
		var k := str(g.get("kawasan"))
		if k != "":
			return k
	return kawasan_titik(g.global_position)

func _gate_sah(g) -> bool:
	return g != null and is_instance_valid(g) and g is Node2D and not (g as Node).is_queued_for_deletion()

## Semua gate sah daripada kumpulan "Pintu", ditambah gate semasa/fallback
## Doorway level jika ada dan belum disenaraikan. Tiada pengambilan node pertama.
func calon_gate_sah() -> Array:
	var hasil: Array = []
	var dilihat: Dictionary = {}
	if bot != null and is_instance_valid(bot) and bot.is_inside_tree():
		for g in bot.get_tree().get_nodes_in_group("Pintu"):
			if _gate_sah(g):
				var id := (g as Node).get_instance_id()
				if not dilihat.has(id):
					dilihat[id] = true
					hasil.append(g)
	if bot != null and is_instance_valid(bot):
		var semasa = bot.get("_gate")
		if _gate_sah(semasa):
			var id2 := (semasa as Node).get_instance_id()
			if not dilihat.has(id2):
				dilihat[id2] = true
				hasil.append(semasa)
		var lvl = bot.get("_level")
		if lvl != null and is_instance_valid(lvl):
			var doorway: Node = lvl.get_node_or_null("Y_Sort_Container/Doorway")
			if _gate_sah(doorway):
				var id3 := (doorway as Node).get_instance_id()
				if not dilihat.has(id3):
					dilihat[id3] = true
					hasil.append(doorway)
	return hasil

func _keutamaan_gate(area_bot: String, area_gate: String, area_dest: String) -> int:
	# Kawasan semasa dahulu (cth base asteroid), kemudian kawasan destinasi,
	# kemudian base utama. Dalam kawasan sama, susunan dibuat ikut jarak.
	if area_bot == "asteroid":
		if area_gate == "asteroid":
			return 0
		if area_dest != "" and area_gate == area_dest:
			return 5
		if area_gate == "base":
			return 10
		return 20
	if area_bot == "base":
		if area_gate == "base":
			return 0
		if area_dest != "" and area_gate == area_dest:
			return 5
		if area_gate == "asteroid":
			return 10
		return 20
	# Bot di angkasa: utamakan gate yang membawa ke kawasan destinasi.
	if area_dest != "" and area_gate == area_dest:
		return 0
	if area_gate == "base":
		return 10
	if area_gate == "asteroid":
		return 20
	return 30

## Susunan gate sah mengikut kawasan semasa -> destinasi -> jarak terdekat.
func senarai_gate_terpilih(destinasi: Vector2 = Vector2.INF) -> Array:
	var pos := _pos_bot()
	if pos == Vector2.INF:
		return []
	var area_bot := kawasan_titik(pos)
	var area_dest := "" if destinasi == Vector2.INF else kawasan_titik(destinasi)
	var calon: Array = []
	for g in calon_gate_sah():
		var node2d := g as Node2D
		var gp := node2d.global_position
		var area_g := _kawasan_gate(node2d)
		var keutamaan := _keutamaan_gate(area_bot, area_g, area_dest)
		calon.append({
			"node": node2d,
			"kawasan": area_g,
			"keutamaan": keutamaan,
			"jarak": pos.distance_to(gp),
		})
	calon.sort_custom(func(a, b):
		if int(a["keutamaan"]) != int(b["keutamaan"]):
			return int(a["keutamaan"]) < int(b["keutamaan"])
		return float(a["jarak"]) < float(b["jarak"]))
	return calon

## Resolver awam: pilih gate sah terdekat dalam kawasan semasa dahulu,
## kemudian kawasan destinasi/base utama. Kemas kini bot._gate.
func pilih_gate(destinasi: Vector2 = Vector2.INF) -> Node2D:
	var senarai := senarai_gate_terpilih(destinasi)
	if senarai.is_empty():
		return null
	var terbaik: Node2D = senarai[0]["node"]
	return terbaik

func _log_gate_terpilih(senarai: Array) -> void:
	if senarai.is_empty():
		return
	var g: Node2D = senarai[0]["node"]
	bot._log("Gate dipilih di (%.0f, %.0f) kawasan=%s calon=%d" % [
		g.global_position.x, g.global_position.y, str(senarai[0].get("kawasan", "")), senarai.size()])

func cari_gate(destinasi: Vector2 = Vector2.INF) -> Node2D:
	var senarai := senarai_gate_terpilih(destinasi)
	if senarai.is_empty():
		return null
	bot._gate = senarai[0]["node"]
	_log_gate_terpilih(senarai)
	return bot._gate

func cari_gate_terdekat(destinasi: Vector2 = Vector2.INF) -> Node2D:
	return pilih_gate(destinasi)

func _gate_boleh_dicapai(gate: Node2D, ke_angkasa: bool) -> bool:
	if gate == null or not is_instance_valid(gate):
		return false
	if "boleh_dicapai" in gate and not bool(gate.get("boleh_dicapai")):
		return false
	var nav = bot.get("bot_nav_storage")
	if nav == null or not is_instance_valid(nav) or not nav.has_method("boleh_capai"):
		return true
	if bool(nav.boleh_capai(gate.global_position)):
		return true
	for ct in _calon_titik_gate(ke_angkasa, gate):
		if bool(nav.boleh_capai(ct)):
			return true
	return false

# ---- UTILITI ----

func _ruang_fizik() -> PhysicsDirectSpaceState2D:
	if bot.bot_nav_storage != null:
		var r = bot.bot_nav_storage.ruang_fizik()
		if r != null:
			return r
	if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.is_inside_tree():
		var w: World2D = bot._pemain.get_world_2d()
		if w != null:
			return w.direct_space_state
	return null

func _dalam_base_raycast(c: Vector2) -> bool:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.dalam_base_fizikal(c)
	return false

func _calon_pintu() -> Array:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.calon_pintu_semua()
	return []

func _gen_bot() -> int:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return int(bot.get("_generasi_teleport"))
	return 0

func _dibatalkan(gen: int) -> bool:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return gen != int(bot.get("_generasi_teleport"))
	return false

func _lepas_input() -> void:
	for nama in ["bot_input_lombong", "bot_input_asteroid", "bot_input_storage", "bot_input_energi", "bot_input_pulih", "bot_input_smelter"]:
		var inp = bot.get(nama)
		if inp != null and is_instance_valid(inp) and inp.has_method("lepas_semua_wasd"):
			inp.call("lepas_semua_wasd")

func simpan_pintu(info: Dictionary) -> void:
	if info.is_empty():
		return
	_pintu_terakhir = info.duplicate(false)

func pintu_terakhir() -> Dictionary:
	return _pintu_terakhir.duplicate(false)

func reset_pintu() -> void:
	_pintu_terakhir = {}

func _info_pintu_sah(info: Dictionary) -> bool:
	if info.is_empty():
		return false
	var jenis := str(info.get("jenis", ""))
	if jenis == "asteroid":
		var pos = info.get("pos", Vector2.INF)
		return pos is Vector2 and (pos as Vector2) != Vector2.INF
	var pusat = info.get("pusat", Vector2.INF)
	if not (pusat is Vector2) or (pusat as Vector2) == Vector2.INF:
		return false
	var node = info.get("node", null)
	if node != null and not is_instance_valid(node):
		return false
	return true

func _simpan_gate_utama(gate: Node2D) -> void:
	if gate == null or not is_instance_valid(gate):
		return
	simpan_pintu({"jenis": "utama", "pusat": gate.global_position, "node": gate})

func _jejari_bot() -> float:
	var r = bot.get("JEJARI_LALUAN") if bot != null and is_instance_valid(bot) else null
	if r != null and float(r) > 0.0:
		return float(r)
	return 18.0

func _rect_bentuk_setempat(shape: Shape2D) -> Rect2:
	if shape is RectangleShape2D:
		var s: Vector2 = (shape as RectangleShape2D).size
		return Rect2(-s * 0.5, s)
	if shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		return Rect2(-r, -r, r * 2.0, r * 2.0)
	if shape is CapsuleShape2D:
		var cap := shape as CapsuleShape2D
		return Rect2(-cap.radius, -cap.height * 0.5, cap.radius * 2.0, cap.height)
	if shape is SegmentShape2D:
		var seg := shape as SegmentShape2D
		var mn := Vector2(minf(seg.a.x, seg.b.x), minf(seg.a.y, seg.b.y))
		var mx := Vector2(maxf(seg.a.x, seg.b.x), maxf(seg.a.y, seg.b.y))
		return Rect2(mn, mx - mn)
	if shape is ConvexPolygonShape2D:
		var pts: PackedVector2Array = (shape as ConvexPolygonShape2D).points
		if pts.is_empty():
			return Rect2()
		var r2 := Rect2(pts[0], Vector2.ZERO)
		for pt in pts:
			r2 = r2.expand(pt)
		return r2
	if shape is ConcavePolygonShape2D:
		var segs: PackedVector2Array = (shape as ConcavePolygonShape2D).segments
		if segs.is_empty():
			return Rect2()
		var r3 := Rect2(segs[0], Vector2.ZERO)
		for pt2 in segs:
			r3 = r3.expand(pt2)
		return r3
	return Rect2()

func _rect_transform(rect: Rect2, xf: Transform2D) -> Rect2:
	var p0: Vector2 = xf * rect.position
	var p1: Vector2 = xf * Vector2(rect.end.x, rect.position.y)
	var p2: Vector2 = xf * rect.end
	var p3: Vector2 = xf * Vector2(rect.position.x, rect.end.y)
	var hasil := Rect2(p0, Vector2.ZERO)
	hasil = hasil.expand(p1)
	hasil = hasil.expand(p2)
	hasil = hasil.expand(p3)
	return hasil

func _kumpul_bounds_gate(node: Node, hanya_area: bool = false) -> Rect2:
	if node == null or not is_instance_valid(node):
		return Rect2()
	var hasil := Rect2()
	var ada := false
	var tindanan: Array = []
	if hanya_area:
		if node is Area2D:
			tindanan.append(node)
		for anak in node.get_children():
			if anak is Area2D:
				tindanan.append(anak)
	else:
		tindanan.append(node)
	while not tindanan.is_empty():
		var n = tindanan.pop_back()
		if n is CollisionPolygon2D:
			var cp := n as CollisionPolygon2D
			for pt in cp.polygon:
				var wp: Vector2 = cp.to_global(pt)
				if not ada:
					hasil = Rect2(wp, Vector2.ZERO)
					ada = true
				else:
					hasil = hasil.expand(wp)
		elif n is CollisionShape2D:
			var cs := n as CollisionShape2D
			if cs.shape != null:
				var tempatan := _rect_bentuk_setempat(cs.shape)
				if tempatan.size != Vector2.ZERO:
					var kotak_g := _rect_transform(tempatan, cs.global_transform)
					if not ada:
						hasil = kotak_g
						ada = true
					else:
						hasil = hasil.merge(kotak_g)
		for anak in n.get_children():
			if anak is Node:
				tindanan.append(anak)
	return hasil if ada else Rect2()

## Zon interaksi pintu diambil daripada saiz Area2D/CollisionShape2D sebenar
## node gate. Sandaran nisbah radius bot hanya untuk gate palsu tanpa bentuk.
func _zon_gate(gate: Node2D) -> Rect2:
	if gate == null or not is_instance_valid(gate):
		return Rect2()
	var zon := _kumpul_bounds_gate(gate, true)
	if zon.size.x > 0.0 and zon.size.y > 0.0:
		return zon
	var r := _jejari_bot()
	var pusat: Vector2 = gate.global_position
	var lalai := Rect2(pusat + Vector2(-r * 1.3333, -r * 4.5556), Vector2(r * 2.6667, r * 6.5556))
	var badan := _kumpul_bounds_gate(gate, false)
	if badan.size.x > 0.0 and badan.size.y > 0.0:
		return badan.merge(lalai)
	return lalai

func titik_dalam_gate(gate: Node2D) -> Vector2:
	if gate == null or not is_instance_valid(gate):
		return _pos_bot()
	var zon := _zon_gate(gate)
	if zon.size.x > 0.0 and zon.size.y > 0.0:
		return Vector2(zon.position.x + zon.size.x * 0.5, zon.end.y)
	return gate.global_position

func titik_dalam_gate_terpilih() -> Vector2:
	var g := cari_gate()
	if g != null and is_instance_valid(g):
		return titik_dalam_gate(g)
	return _pos_bot()

## Semua modul beri destinasi; resolver yang tentukan sisi dan gate.
func pastikan_sisi(tujuan: Vector2, label: String = "") -> bool:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	for i in range(4):
		var pos: Vector2 = bot._pemain.global_position
		var area_bot := kawasan_titik(pos)
		var area_tuju := kawasan_titik(tujuan)
		if area_bot == area_tuju:
			return true
		var ke_angkasa: bool = area_bot == "base" or area_bot == "asteroid"
		if label != "":
			bot._log("%s: %s gate (base)" % [label, "keluar" if ke_angkasa else "masuk"])
		var ok: bool = await pergi_dan_guna_gate(ke_angkasa, tujuan)
		if not ok:
			return false
		var pos2: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else pos
		if pos2.distance_to(pos) < 0.5:
			return kawasan_titik(pos2) == area_tuju
	return kawasan_titik(_pos_bot()) == kawasan_titik(tujuan)

func _keadaan_gate_ok(ke_angkasa: bool, gate: Node2D) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain) or gate == null or not is_instance_valid(gate):
		return false
	var pos: Vector2 = bot._pemain.global_position
	var tol: float = 2.0
	var zon := _zon_gate(gate)
	if zon.size.x > 0.0:
		tol = maxf(tol, zon.size.x * 0.08)
	if ke_angkasa:
		return pos.y < gate.global_position.y - tol
	return pos.y > gate.global_position.y + tol

func _gate_dalam_julat(gate: Node2D) -> bool:
	if gate == null or not is_instance_valid(gate) or bot._pemain == null:
		return false
	return bool(gate.get("player_in_range"))

func _dalam_bilik_gate(gate: Node2D) -> bool:
	if gate == null or not is_instance_valid(gate) or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var zon := _zon_gate(gate)
	var jejari: float = 0.0
	if zon.size.x > 0.0 and zon.size.y > 0.0:
		jejari = maxf(zon.size.x, zon.size.y) * 0.75
	else:
		jejari = _jejari_bot() * 5.0
	return bot._pemain.global_position.distance_to(titik_dalam_gate(gate)) <= jejari

func _calon_titik_gate(_ke_angkasa: bool, gate: Node2D) -> Array:
	var hasil: Array = []
	if gate == null or not is_instance_valid(gate):
		return hasil
	if not (gate is Node2D):
		return hasil
	var zon := _zon_gate(gate as Node2D)
	var cx: float = zon.position.x + zon.size.x * 0.5
	var dx1: float = zon.size.x * 0.25
	var dx2: float = zon.size.x * 0.125
	if _dalam_bilik_gate(gate as Node2D):
		var y_dalam: float = zon.end.y - zon.size.y * 0.22
		var dy: float = zon.size.y * 0.03
		hasil.append(Vector2(cx, y_dalam))
		hasil.append(Vector2(cx - dx1, y_dalam - dy))
		hasil.append(Vector2(cx + dx1, y_dalam - dy))
		hasil.append(Vector2(cx - dx1 * 0.67, y_dalam + dy))
		hasil.append(Vector2(cx + dx1 * 0.67, y_dalam + dy))
	else:
		var y_luar: float = zon.position.y + zon.size.y * 0.12
		var dy2: float = zon.size.y * 0.02
		hasil.append(Vector2(cx, y_luar))
		hasil.append(Vector2(cx - dx1, y_luar))
		hasil.append(Vector2(cx + dx1, y_luar))
		hasil.append(Vector2(cx - dx2, y_luar + dy2))
		hasil.append(Vector2(cx + dx2, y_luar + dy2))
	return hasil

func _guna_satu_gate(ke_angkasa: bool, gate: Node2D, destinasi: Vector2 = Vector2.INF) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain) or gate == null or not is_instance_valid(gate):
		return false
	bot._gate = gate
	var label := "keluar base" if ke_angkasa else "masuk base"
	var gen := _gen_bot()
	if _keadaan_gate_ok(ke_angkasa, gate):
		bot._log("Gate %s: bot sudah di sisi %s (posisi)." % [label, "angkasa" if ke_angkasa else "base"])
		_simpan_gate_utama(gate)
		return true
	if not ke_angkasa and _dalam_bilik_gate(gate):
		bot._log("Gate %s: bot sudah dalam base." % label)
		_simpan_gate_utama(gate)
		return true
	if not _gate_boleh_dicapai(gate, ke_angkasa):
		bot._log("Gate %s: gate di (%.0f, %.0f) tidak boleh dicapai; cuba gate sah seterusnya." % [
			label, gate.global_position.x, gate.global_position.y])
		return false
	# Laluan A* kongsi ke pintu permanen terpilih.
	var nav_k = bot.bot_nav_storage
	if nav_k != null and nav_k.has_method("lintas_pintu") and nav_k.has_method("cari_pintu") and nav_k.has_method("ada_grid") and bool(nav_k.ada_grid()):
		var sas_k: Vector2 = destinasi if destinasi != Vector2.INF else Vector2.INF
		var info_k: Dictionary = nav_k.cari_pintu(sas_k, not ke_angkasa, gate.global_position)
		if bool(info_k.get("ok", false)):
			bot._log("Gate %s: guna laluan A* kongsi ke pintu permanen di (%.0f, %.0f)." % [label, gate.global_position.x, gate.global_position.y])
			var ok_k: bool = await nav_k.lintas_pintu(sas_k, not ke_angkasa, 20.0, gate.global_position)
			var pos_k: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else gate.global_position
			if ok_k and _keadaan_gate_ok(ke_angkasa, gate):
				bot._log("Gate %s: berjaya pos=(%.0f, %.0f)." % [label, pos_k.x, pos_k.y])
				_simpan_gate_utama(gate)
				return true
			bot._log("Gate %s: GAGAL lalu pintu permanen kongsi; pos=(%.0f, %.0f); cuba laluan gate alternatif." % [label, pos_k.x, pos_k.y])
			_lepas_input()
			await bot.get_tree().physics_frame
	# Laluan manual berasaskan titik interaksi gate sebenar (klik).
	bot._log("Gate %s: mula (gate %.0f, %.0f)." % [label, gate.global_position.x, gate.global_position.y])
	var calon := _calon_titik_gate(ke_angkasa, gate)
	var jarak_mula: float = bot._pemain.global_position.distance_to(gate.global_position)
	var akhir_total := Time.get_ticks_msec() + int(minf(40000.0, maxf(12000.0, jarak_mula * 80.0 + 12000.0)))
	var percubaan := 0
	var gate_digunakan := false
	while Time.get_ticks_msec() < akhir_total and not _keadaan_gate_ok(ke_angkasa, gate):
		if _dibatalkan(gen):
			_lepas_input()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			_lepas_input()
			return false
		if bot.bot_pulih != null and bot.bot_pulih.has_method("_perlu_respawn") and bool(bot.bot_pulih.call("_perlu_respawn")):
			_lepas_input()
			return false
		if bot.tenaga() <= 0.0:
			_lepas_input()
			bot._log("Gate %s: tenaga kosong; gagal menghampiri gate." % label)
			return false
		if _gate_dalam_julat(gate):
			break
		percubaan += 1
		var ct: Vector2 = calon[(percubaan - 1) % calon.size()]
		var pos: Vector2 = bot._pemain.global_position
		bot._log("Gate %s: cuba #%d ke (%.0f, %.0f) dari (%.0f, %.0f) jarak=%.0f" % [
			label, percubaan, ct.x, ct.y, pos.x, pos.y, pos.distance_to(gate.global_position)])
		if bot.bot_nav_lombong != null:
			var maks_jalan: float = clampf(pos.distance_to(ct) * 0.06 + 10.0, 14.0, 50.0)
			await bot.bot_nav_lombong.jalan_grid(ct, 4.0, maks_jalan, "gate %s" % label, true)
		_lepas_input()
		await bot.get_tree().physics_frame
		if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
			break
		if ke_angkasa and percubaan == 1 and bot.bot_nav_storage != null and bot.bot_nav_storage.has_method("laluan_keluar_alt"):
			await bot.bot_nav_storage.laluan_keluar_alt(ct, 8.0)
			_lepas_input()
			await bot.get_tree().physics_frame
			if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
				break
		if percubaan >= calon.size():
			if bot.bot_nav_lombong != null:
				await bot.bot_nav_lombong.jalan_ke(ct, 6.0, 8.0, "gate %s terus" % label)
			_lepas_input()
			await bot.get_tree().physics_frame
			if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
				break
			if percubaan >= calon.size() + 2:
				break
	if _gate_dalam_julat(gate) and (not _keadaan_gate_ok(ke_angkasa, gate) or not gate_digunakan):
		var pusat_klik: Vector2 = gate.global_position + Vector2(0.0, -8.0)
		var akhir_klik := Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < akhir_klik:
			if _dibatalkan(gen) or bot._pemain == null or not is_instance_valid(bot._pemain):
				break
			if gate_digunakan and _keadaan_gate_ok(ke_angkasa, gate):
				break
			if bot.bot_input_lombong != null:
				await bot.bot_input_lombong.klik_dunia(pusat_klik)
			elif bot.bot_input_storage != null:
				await bot.bot_input_storage.klik_dunia(pusat_klik)
			gate_digunakan = true
			await bot._tunggu(0.15)
			if _keadaan_gate_ok(ke_angkasa, gate):
				break
			await bot.get_tree().physics_frame
	_lepas_input()
	await bot.get_tree().physics_frame
	var berjaya := _keadaan_gate_ok(ke_angkasa, gate)
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var state_akhir: String = bot._nama_state() if bot.has_method("_nama_state") else "?"
	if berjaya:
		bot._log("Gate %s: berjaya pos=(%.0f, %.0f) state=%s." % [label, pos_akhir.x, pos_akhir.y, state_akhir])
		_simpan_gate_utama(gate)
	else:
		if not _gate_dalam_julat(gate):
			bot._log("Gate %s: GAGAL capai kawasan gate (pos=(%.0f, %.0f) jarak=%.0f)." % [
				label, pos_akhir.x, pos_akhir.y, pos_akhir.distance_to(gate.global_position)])
		else:
			bot._log("Gate %s: GAGAL melintas gate; masih di pos=(%.0f, %.0f) state=%s." % [label, pos_akhir.x, pos_akhir.y, state_akhir])
	return berjaya

## Keserasian awam: gate utama dipilih melalui resolver yang sama.
func _guna_gate_utama(ke_angkasa: bool) -> bool:
	var gate := cari_gate()
	if gate == null:
		bot._log("Gate %s: tiada gate sah." % ("keluar base" if ke_angkasa else "masuk base"))
		return false
	return await _guna_satu_gate(ke_angkasa, gate)

func pergi_ke_base_utama(ke_angkasa: bool) -> bool:
	return await pergi_dan_guna_gate(ke_angkasa)

## Sasaran storage yang berada di dalam asteroid (jika ada).
func _sasaran_asteroid(nav) -> Vector2:
	if nav == null or not nav.has_method("dalam_asteroid_fizik"):
		return Vector2.INF
	var sasaran: Vector2 = Vector2.INF
	if nav.has_method("sasaran_storage_dalam"):
		sasaran = nav.sasaran_storage_dalam()
	if sasaran != Vector2.INF and bool(nav.dalam_asteroid_fizik(sasaran)):
		return sasaran
	return Vector2.INF

func _masuk_asteroid(nav, sasaran: Vector2, pos_mula: Vector2) -> bool:
	bot._log("Gate masuk base asteroid: mula dari (%.0f, %.0f)." % [pos_mula.x, pos_mula.y])
	var ok := false
	if nav.has_method("jalan_masuk_asteroid"):
		ok = await nav.jalan_masuk_asteroid(sasaran, 45.0)
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position
	var berjaya: bool = ok and bool(nav.dalam_asteroid_fizik(pos_akhir))
	if berjaya:
		simpan_pintu({"jenis": "asteroid", "pos": pos_akhir, "pusat": pos_akhir})
	var nama_state: String = bot._nama_state() if bot.has_method("_nama_state") else "?"
	bot._log("Gate masuk base asteroid: %s pos=(%.0f, %.0f) state=%s." % [
		"berjaya" if berjaya else "GAGAL", pos_akhir.x, pos_akhir.y, nama_state])
	return berjaya

func _titik_luar_asteroid(nav, pos_masuk: Vector2) -> Vector2:
	if nav == null or not nav.has_method("dalam_asteroid_fizik"):
		return Vector2.INF
	if not bool(nav.dalam_asteroid_fizik(pos_masuk)):
		return pos_masuk
	var pusat := Vector2.ZERO
	if nav.has_method("pusat_asteroid"):
		pusat = nav.pusat_asteroid()
	var arah := pos_masuk - pusat
	if arah.length() < 1.0:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	for i in range(1, 48):
		var c: Vector2 = pos_masuk + arah * (float(i) * 8.0)
		if not bool(nav.dalam_asteroid_fizik(c)):
			return c + arah * 40.0
	return Vector2.INF

func _keluar_via_asteroid(nav, pos_mula: Vector2, guna_semasa: bool = false) -> bool:
	var pos_masuk: Vector2 = _pintu_terakhir.get("pos", Vector2.INF)
	if guna_semasa or pos_masuk == Vector2.INF:
		pos_masuk = pos_mula
	if nav.has_method("dalam_asteroid_fizik") and not bool(nav.dalam_asteroid_fizik(pos_masuk)):
		return false
	var tujuan := _titik_luar_asteroid(nav, pos_masuk)
	if tujuan == Vector2.INF:
		return false
	bot._log("Gate keluar base asteroid: guna semula titik masuk (%.0f, %.0f) ke luar (%.0f, %.0f)." % [
		pos_masuk.x, pos_masuk.y, tujuan.x, tujuan.y])
	var jarak: float = pos_mula.distance_to(tujuan)
	var maks: float = clampf(jarak / 10.0 + 15.0, 20.0, 160.0)
	var ok := false
	if nav.has_method("pergi_ke"):
		ok = await nav.pergi_ke(tujuan, {"mod": "fizik", "julat": 8.0, "maks": maks, "label": "keluar base asteroid"})
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		ok = not bool(nav.dalam_asteroid_fizik(bot._pemain.global_position))
	_lepas_input()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else pos_mula
	var keluar: bool = not bool(nav.dalam_asteroid_fizik(pos_akhir))
	bot._log("Gate keluar base asteroid: %s pos=(%.0f, %.0f)." % [
		"berjaya" if keluar else "GAGAL", pos_akhir.x, pos_akhir.y])
	return keluar

func pergi_dan_guna_gate(ke_angkasa: bool, destinasi: Vector2 = Vector2.INF) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var label := "keluar base" if ke_angkasa else "masuk base"
	var nav = bot.get("bot_nav_storage")
	# 1. Masuk base asteroid dari angkasa: terbang masuk asteroid jika tiada
	# gate sah di asteroid destinasi; jika ada gate asteroid, resolver cuba dahulu.
	if not ke_angkasa and nav != null and is_instance_valid(nav) and nav.has_method("dalam_asteroid_fizik"):
		var pos0: Vector2 = bot._pemain.global_position
		if bool(nav.dalam_asteroid_fizik(pos0)):
			return true
		var sasaran_ast := _sasaran_asteroid(nav)
		if sasaran_ast == Vector2.INF and destinasi != Vector2.INF and bool(nav.dalam_asteroid_fizik(destinasi)):
			sasaran_ast = destinasi
		if sasaran_ast != Vector2.INF:
			var ada_gate_ast := false
			for g in calon_gate_sah():
				var gn := g as Node2D
				if _kawasan_gate(gn) == "asteroid" and bool(nav.dalam_asteroid_fizik(gn.global_position)):
					ada_gate_ast = true
					break
			if not ada_gate_ast:
				return await _masuk_asteroid(nav, sasaran_ast, pos0)
	# 2. Resolver gate sah: kawasan semasa -> destinasi -> jarak; cuba satu-satu
	# sehingga berjaya. Gate seterusnya dalam kawasan sama dicuba dahulu.
	var calon_gate := senarai_gate_terpilih(destinasi)
	if not calon_gate.is_empty():
		bot._gate = calon_gate[0]["node"]
		_log_gate_terpilih(calon_gate)
		for entri in calon_gate:
			var gate: Node2D = entri["node"]
			var berjaya_gate: bool = await _guna_satu_gate(ke_angkasa, gate, destinasi)
			if berjaya_gate:
				return true
			bot._log("Gate %s: gate di (%.0f, %.0f) gagal; cuba gate sah seterusnya." % [
				label, gate.global_position.x, gate.global_position.y])
	# 3. Laluan pintu binaan pemain / posisi masuk asteroid (enjin nav kongsi).
	if nav == null or not is_instance_valid(nav):
		return false
	var pos_mula: Vector2 = bot._pemain.global_position
	var di_dalam_fiz: bool = bool(nav.dalam_base_fizikal(pos_mula)) if nav.has_method("dalam_base_fizikal") else false
	var di_asteroid: bool = nav.has_method("dalam_asteroid_fizik") and bool(nav.dalam_asteroid_fizik(pos_mula))
	if ke_angkasa:
		if not di_dalam_fiz and not di_asteroid:
			bot._log("Gate %s: bot sudah di luar base fizikal." % label)
			return true
		if di_asteroid and _info_pintu_sah(_pintu_terakhir) and str(_pintu_terakhir.get("jenis", "")) == "asteroid":
			if await _keluar_via_asteroid(nav, pos_mula):
				return true
			bot._log("Gate %s: laluan titik masuk asteroid gagal; cuba semasa." % label)
	else:
		if di_dalam_fiz:
			bot._log("Gate %s: bot sudah dalam base fizikal." % label)
			return true
	bot._log("Gate %s: mula (fasa pintu 4 arah)." % label)
	var sasaran: Vector2 = Vector2.INF
	if not ke_angkasa:
		sasaran = nav.sasaran_storage_dalam()
	var pilihan := Vector2.INF
	if _info_pintu_sah(_pintu_terakhir) and str(_pintu_terakhir.get("jenis", "")) != "asteroid":
		pilihan = _pintu_terakhir.get("pusat", Vector2.INF)
	var ok: bool = await nav.lintas_pintu(sasaran, not ke_angkasa, 16.0, pilihan)
	var guna_fallback_asteroid := false
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		bot._log("Gate %s: cuba laluan alternatif." % label)
		if ke_angkasa and nav.has_method("laluan_keluar_alt"):
			var sasaran_alt: Vector2 = sasaran if sasaran != Vector2.INF else pos_mula
			if di_asteroid and sasaran == Vector2.INF:
				var t_luar: Vector2 = _titik_luar_asteroid(nav, pos_mula)
				if t_luar != Vector2.INF:
					sasaran_alt = t_luar
			ok = await nav.laluan_keluar_alt(sasaran_alt, 8.0)
		if not ok:
			ok = await nav.lintas_pintu(sasaran, not ke_angkasa, 12.0, pilihan)
	var cuba_fallback_asteroid := false
	if not ok and ke_angkasa and di_asteroid and bot._pemain != null and is_instance_valid(bot._pemain):
		bot._log("Gate %s: tiada pintu binaan; cuba keluar ikut arah asteroid." % label)
		cuba_fallback_asteroid = true
		ok = await _keluar_via_asteroid(nav, pos_mula, true)
		guna_fallback_asteroid = ok
	if ok and not guna_fallback_asteroid:
		var info_p: Dictionary = nav.pintu_semasa() if nav.has_method("pintu_semasa") else {}
		if not info_p.is_empty():
			var simpan: Dictionary = info_p.duplicate(false)
			simpan["jenis"] = "pintu"
			simpan_pintu(simpan)
	if bot.bot_input_storage != null:
		bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null else pos_mula
	var di_dalam_akhir: bool = nav.dalam_base_fizikal(pos_akhir)
	var berjaya: bool = (not di_dalam_akhir) if ke_angkasa else di_dalam_akhir
	if cuba_fallback_asteroid:
		berjaya = berjaya and ok
	if not berjaya and nav.has_method("debug_selesai_pintu"):
		nav.debug_selesai_pintu()
	bot._log("Gate %s: %s pos=(%.0f, %.0f) dalam_base=%s" % [
		label, "berjaya" if berjaya else "GAGAL", pos_akhir.x, pos_akhir.y, str(di_dalam_akhir)])
	return berjaya

func titik_luar_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_luar_pintu(bot.bot_nav_storage.sasaran_storage_dalam())

func titik_dalam_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_dalam_pintu(bot.bot_nav_storage.sasaran_storage_dalam())
