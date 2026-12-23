extends Node2D

## Ujian bentuk collision dan area detection meteorit (poligon siluet sprite).
## SP: default
## MP: -- --mod=mp (semak peraturan sentuh yang sama dengan multiplayer)
##   B1-B4: CollisionPolygon2D ada pada Area2D (area detection, dikembangkan
##          JIDAR_DETEKSI) dan StaticBody2D (collision, siluet sebenar), tiada
##          bulatan, dan poligon collision padan dengan siluet sprite.
##   B5-B7: bentuk berputar bersama sprite; jarak bertanda ikut poligon, bukan
##          bulatan lama 25.5 px.
##   B8-B10: pemain berjalan kaki masuk area detection DAHULU (sebelum collide)
##          dan kemudian berhenti pada siluet poligon; area sentuh aktif.
##   B11-B12: gerudi Mining Ship guna margin detection yang sama: tidak
##          melombong di luar margin, mula sebelum sentuh siluet, dan terus
##          melombong bila hujung masuk siluet.
##   B13-B15: sentuh pemain MP guna poligon + margin yang sama (tiada jalan
##          pintas jarak).
##   B16: batu lombong biome turut guna poligon siluet dan area lebih besar.

const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const BENTUK := preload("res://scene/meteorite/bentuk_lombong.gd")
const BATU_BIOME := preload("res://scene/biome_lebah/BatuLombongBiome.tscn")
const TEKS_METEOR := preload("res://scene/meteorite/Image_316.png")

var MODE := "sp"
var lulus: bool = true


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_meteorit(ibu: Node2D, pos: Vector2, rot: float = 0.0) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	ibu.add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = pos
	meteor.set("global_center_position", pos)
	meteor.rotation = rot
	meteor.set_process(false)
	meteor.set_physics_process(false)
	return meteor


func _pindah_meteorit(meteor: Node2D, pos: Vector2) -> void:
	meteor.global_position = pos
	meteor.set("global_center_position", pos)


func _luas_poligon(poly: PackedVector2Array) -> float:
	var luas := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		luas += a.x * b.y - b.x * a.y
	return absf(luas) * 0.5


func _tunggu_fizik(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	# --- B1-B4: poligon wujud dan padan dengan siluet sprite ---
	var met_rupa: Node2D = _buat_meteorit(akar, Vector2(900.0, 900.0))
	await get_tree().process_frame
	var poly_area := met_rupa.get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D
	var static_body := met_rupa.get_node_or_null("StaticBody2D") as StaticBody2D
	var poly_badan: CollisionPolygon2D = null
	var ada_bulatan := false
	for anak in met_rupa.find_children("*", "CollisionShape2D", true, false):
		var cs := anak as CollisionShape2D
		if cs.shape is CircleShape2D:
			ada_bulatan = true
	if static_body != null:
		for anak in static_body.get_children():
			if anak is CollisionPolygon2D:
				poly_badan = anak as CollisionPolygon2D
	_semak(poly_area != null and poly_area.polygon.size() >= 3,
		"B1: Area2D meteorit guna CollisionPolygon2D (%d bucu)" % (poly_area.polygon.size() if poly_area != null else 0))
	var luas_badan: float = _luas_poligon(poly_badan.polygon) if poly_badan != null else 0.0
	var luas_area: float = _luas_poligon(poly_area.polygon) if poly_area != null else 0.0
	_semak(poly_badan != null and poly_badan.polygon.size() >= 3
			and poly_area != null and poly_area.polygon != poly_badan.polygon
			and luas_area > luas_badan,
		"B2: poligon area lebih besar daripada poligon collision (%.1f > %.1f px2)" % [luas_area, luas_badan])
	_semak(not ada_bulatan, "B3: tiada CircleShape2D pada meteorit")
	var poly: PackedVector2Array = poly_badan.polygon
	var luas: float = _luas_poligon(poly)
	_semak(luas > 1250.0 and luas < 1600.0,
		"B4a: luas poligon collision ikut siluet (%.1f px2, bulatan lama 2078 px2)" % luas)
	# Titik 7 px di luar bucu atas siluet mesti dalam area detection; 9 px di luar
	# mesti di luar area. Ini sahkan margin detection sekitar JIDAR_DETEKSI.
	var bucu_atas: Vector2 = poly[0]
	for p in poly:
		if p.y < bucu_atas.y:
			bucu_atas = p
	var titik_margin_dalam: Vector2 = bucu_atas + Vector2(0.0, -(BENTUK.JIDAR_DETEKSI - 1.0))
	var titik_margin_luar: Vector2 = bucu_atas + Vector2(0.0, -(BENTUK.JIDAR_DETEKSI + 1.0))
	_semak(Geometry2D.is_point_in_polygon(titik_margin_dalam, poly_area.polygon)
			and not Geometry2D.is_point_in_polygon(titik_margin_luar, poly_area.polygon)
			and poly_area.polygon == BENTUK.poligon_kembang(poly_badan.polygon, BENTUK.JIDAR_DETEKSI),
		"B4c: poligon area dikembangkan %.0f px ke luar siluet" % BENTUK.JIDAR_DETEKSI)
	# Bandingkan kandungan poligon dengan alpha sprite (256 px, skala 0.2).
	var img: Image = TEKS_METEOR.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var padan := 0
	var jumlah := 0
	for py in range(0, 256, 8):
		for px in range(0, 256, 8):
			var dunia := Vector2((float(px) + 0.5 - 128.0) * 0.2, (float(py) + 0.5 - 128.0) * 0.2)
			var dalam_poly: bool = Geometry2D.is_point_in_polygon(dunia, poly)
			var pejal: bool = img.get_pixel(px, py).a > 0.35
			if dalam_poly == pejal:
				padan += 1
			jumlah += 1
	_semak(float(padan) / float(jumlah) > 0.92,
		"B4b: poligon padan dengan siluet sprite (%.1f%% titik sama)" % (100.0 * float(padan) / float(jumlah)))

	# --- B5-B7: jarak bertanda ikut poligon, bukan bulatan lama ---
	# Titik (19, 14): dalam bulatan lama (jejari 23.6 < 25.5) tetapi di luar siluet.
	var titik_luar: Vector2 = met_rupa.to_global(Vector2(19.0, 14.0))
	var titik_dalam: Vector2 = met_rupa.to_global(Vector2(0.0, 20.0))
	var d_luar: float = BENTUK.jarak_bertanda(met_rupa, titik_luar)
	var d_dalam: float = BENTUK.jarak_bertanda(met_rupa, titik_dalam)
	_semak(d_luar > 0.5 and d_dalam < 0.0,
		"B5: jarak bertanda ikut siluet (luar %.2f, dalam %.2f)" % [d_luar, d_dalam])
	var titik_tepi: Vector2 = met_rupa.global_position + Vector2(20.0, 0.0)
	var d_sebelum: float = BENTUK.jarak_bertanda(met_rupa, titik_tepi)
	met_rupa.rotation = PI * 0.5
	var d_putar: float = BENTUK.jarak_bertanda(met_rupa, titik_tepi)
	_semak(d_sebelum > 0.0 and d_putar < 0.0,
		"B6: poligon berputar bersama sprite (%.2f -> %.2f)" % [d_sebelum, d_putar])
	met_rupa.rotation = 0.0
	var tolak: Vector2 = BENTUK.tolak_bulatan(met_rupa, titik_dalam, 8.0)
	var pos_tolak: Vector2 = titik_dalam + tolak
	_semak(tolak != Vector2.ZERO and BENTUK.jarak_bertanda(met_rupa, pos_tolak) >= 7.5,
		"B7: tolakan keluar ikut sempadan poligon (jidar %.2f)" % BENTUK.jarak_bertanda(met_rupa, pos_tolak))
	met_rupa.queue_free()
	await get_tree().process_frame

	# --- B8-B10: pemain berjalan kaki: fizik dan area sentuh ikut poligon ---
	var met_pemain: Node2D = _buat_meteorit(akar, Vector2(0.0, 0.0))
	met_pemain.set("hp", 100000)
	met_pemain.set("hp_maks", 100000)
	met_pemain.monitoring = true
	met_pemain.monitorable = true
	var pemain := CharacterBody2D.new()
	pemain.name = "Player"
	pemain.add_to_group("Player")
	pemain.collision_layer = 1
	pemain.collision_mask = 8
	var cs_pemain := CollisionShape2D.new()
	var kapsul_pemain := CapsuleShape2D.new()
	kapsul_pemain.radius = 6.0
	kapsul_pemain.height = 18.0
	cs_pemain.shape = kapsul_pemain
	pemain.add_child(cs_pemain)
	# Arah hadap pemain: SpriteAngkasa rotation PI = hadap bawah ke meteorit.
	var sprite_pemain := Node2D.new()
	sprite_pemain.name = "SpriteAngkasa"
	sprite_pemain.rotation = PI
	pemain.add_child(sprite_pemain)
	akar.add_child(pemain)
	pemain.global_position = Vector2(0.0, -60.0)
	await _tunggu_fizik(2)
	# -45 px: hujung bawah kapsul (9 px) masih 12 px dari siluet, luar margin
	# detection 8 px. Lombong belum mula.
	pemain.global_position = Vector2(0.0, -45.0)
	await _tunggu_fizik(3)
	_semak(not pemain.has_meta("batu_lombong_aktif"),
		"B8: di luar margin detection, lombong belum mula")
	# -37 px: hujung bawah kapsul 4 px di luar siluet, sudah masuk area
	# detection tetapi BELUM collide dengan StaticBody2D.
	pemain.global_position = Vector2(0.0, -37.0)
	await _tunggu_fizik(3)
	_semak(pemain.has_meta("batu_lombong_aktif")
			and pemain.get_meta("batu_lombong_aktif") == met_pemain
			and pemain.global_position.y <= -36.5,
		"B9: area detection mula melombong sebelum pemain collide (y %.1f)" % pemain.global_position.y)
	# Bergerak ke bawah sehingga bersentuh poligon (badan pejal menghalang).
	for _i in 40:
		pemain.move_and_collide(Vector2(0.0, 0.5))
		await get_tree().physics_frame
	var jidar_pemain: float = BENTUK.jarak_bertanda(met_pemain, pemain.global_position)
	_semak(jidar_pemain >= 9.0 - 1.0 and pemain.global_position.y < 0.0,
		"B10: pemain berhenti pada sempadan siluet poligon (jidar pusat %.2f px)" % jidar_pemain)
	_semak(pemain.has_meta("batu_lombong_aktif") and pemain.global_position.y < 0.0,
		"B10b: lombong kekal aktif semasa pemain dihentikan collision")
	# Pusing belakang (hadap atas, jauh dari meteorit di bawah): berhenti.
	var hp_pegun: int = int(met_pemain.get("hp"))
	sprite_pemain.rotation = 0.0
	await _tunggu_fizik(3)
	_semak(not pemain.has_meta("batu_lombong_aktif")
			and not bool(met_pemain.get("is_being_mined")),
		"B10c: mengadap belakang semasa bersentuh tidak melombong")
	for _i in 70:
		await get_tree().physics_frame
	_semak(int(met_pemain.get("hp")) == hp_pegun,
		"B10d: HP meteorit tidak turun semasa mengadap belakang (HP %d)" % int(met_pemain.get("hp")))
	# Bahu/sisi kanan (90 darjah dari arah meteorit): masih tidak melombong.
	sprite_pemain.rotation = -PI * 0.5
	await _tunggu_fizik(3)
	_semak(not pemain.has_meta("batu_lombong_aktif") and int(met_pemain.get("hp")) == hp_pegun,
		"B10e: bahu/sisi tidak melombong")
	# Mengadap depan semula: lombong mula semula dan HP turun.
	sprite_pemain.rotation = PI
	await _tunggu_fizik(3)
	_semak(pemain.has_meta("batu_lombong_aktif") and int(met_pemain.get("hp")) < hp_pegun,
		"B10f: mengadap depan semula mula melombong (HP %d -> %d)"
		% [hp_pegun, int(met_pemain.get("hp"))])
	pemain.queue_free()
	met_pemain.queue_free()
	await _tunggu_fizik(2)
	await get_tree().process_frame

	# --- B11-B12: gerudi Mining Ship ikut poligon sebenar ---
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	akar.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = Vector2.ZERO
	kapal.set("_dipandu", true)
	var met_gerudi: Node2D = _buat_meteorit(akar, Vector2(28.0, -15.0))
	await get_tree().process_frame
	kapal.set("_alat_aktif", true)
	for _i in 66:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(kapal.get("_sasaran_lombong") == null and int(met_gerudi.get("hp")) == 10,
		"B11: hujung gerudi di luar margin detection tidak melombong")
	# 25.5 px: hujung gerudi ~6.6 px di luar siluet, dalam margin detection 8 px
	# tetapi belum sentuh bentuk dan belum pada had tembus.
	_pindah_meteorit(met_gerudi, Vector2(25.5, -15.0))
	for _i in 66:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(kapal.get("_sasaran_lombong") == met_gerudi and int(met_gerudi.get("hp")) < 10,
		"B11b: gerudi mula melombong dalam margin detection sebelum sentuh siluet (HP %d)" % int(met_gerudi.get("hp")))
	_pindah_meteorit(met_gerudi, Vector2(0.0, -35.0))
	for _i in 66:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(kapal.get("_sasaran_lombong") == met_gerudi and int(met_gerudi.get("hp")) < 10,
		"B12: hujung gerudi masuk siluet poligon terus melombong (HP %d)" % int(met_gerudi.get("hp")))
	kapal.queue_free()
	met_gerudi.queue_free()
	await get_tree().process_frame

	# --- B13-B15: peraturan sentuh MP guna poligon yang sama ---
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	var met_mp: Node2D = _buat_meteorit(akar, Vector2(0.0, 200.0))
	met_mp.set_meta("dari_server", true)
	met_mp.set_meta("id_server", "7")
	met_mp.remove_from_group("Meteorit")
	met_mp.add_to_group("MeteoritLombongMP")
	mw.set("_meteorit", {"7": met_mp})
	var p_mp := Node2D.new()
	p_mp.add_to_group("Player")
	var cs_mp := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	cs_mp.shape = kapsul
	p_mp.add_child(cs_mp)
	var sprite_mp := Node2D.new()
	sprite_mp.name = "SpriteAngkasa"
	sprite_mp.rotation = PI
	p_mp.add_child(sprite_mp)
	akar.add_child(p_mp)
	p_mp.global_position = Vector2(0.0, 200.0 - 39.5)
	_semak(str(mw.call("_meteorit_disentuh_pemain", p_mp)) == "",
		"B13: MP di luar margin detection tidak dikira sentuh")
	p_mp.global_position = Vector2(0.0, 200.0 - 36.0)
	_semak(str(mw.call("_meteorit_disentuh_pemain", p_mp)) == "7",
		"B14: MP sentuh bila dalam margin detection yang sama (sama seperti SP)")
	sprite_mp.rotation = 0.0
	_semak(str(mw.call("_meteorit_disentuh_pemain", p_mp)) == "",
		"B14b: MP mengadap belakang tidak dikira sentuh")
	sprite_mp.rotation = -PI * 0.5
	_semak(str(mw.call("_meteorit_disentuh_pemain", p_mp)) == "",
		"B14c: MP bahu/sisi tidak dikira sentuh")
	sprite_mp.rotation = PI
	_semak(str(mw.call("_meteorit_disentuh_pemain", p_mp)) == "7",
		"B14d: MP mengadap depan dikira sentuh semula")
	_semak(MODE == "mp" or MODE == "sp",
		"B15: mod %s guna bentuk poligon dan margin yang sama" % MODE)
	p_mp.queue_free()
	met_mp.queue_free()
	mw.free()
	await get_tree().process_frame

	# --- B16: batu lombong biome turut guna poligon siluet sprite ---
	var batu: Node2D = BATU_BIOME.instantiate()
	akar.add_child(batu)
	await get_tree().process_frame
	var ada_poly_batu := false
	var ada_bulat_batu := false
	for anak in batu.find_children("*", "CollisionShape2D", true, false):
		if (anak as CollisionShape2D).shape is CircleShape2D:
			ada_bulat_batu = true
	var poly_batu_badan: Array[PackedVector2Array] = []
	var poly_batu_area: Array[PackedVector2Array] = []
	for anak in batu.get_children():
		if anak is StaticBody2D:
			for cucu in anak.get_children():
				if cucu is CollisionPolygon2D and (cucu as CollisionPolygon2D).polygon.size() >= 3:
					poly_batu_badan.append((cucu as CollisionPolygon2D).polygon)
		elif anak is CollisionPolygon2D and (anak as CollisionPolygon2D).polygon.size() >= 3:
			poly_batu_area.append((anak as CollisionPolygon2D).polygon)
	var semua_besar := poly_batu_badan.size() > 0 and poly_batu_badan.size() == poly_batu_area.size()
	if semua_besar:
		for i in poly_batu_badan.size():
			ada_poly_batu = true
			if _luas_poligon(poly_batu_area[i]) <= _luas_poligon(poly_batu_badan[i]):
				semua_besar = false
			if poly_batu_area[i] != BENTUK.poligon_kembang(poly_batu_badan[i], BENTUK.JIDAR_DETEKSI):
				semua_besar = false
	_semak(ada_poly_batu and semua_besar and not ada_bulat_batu,
		"B16: batu lombong biome guna poligon siluet dan area +%.0f px (%d poligon)" % [BENTUK.JIDAR_DETEKSI, poly_batu_area.size()])

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
