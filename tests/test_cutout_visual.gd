extends Node2D

## Ujian headless sistem cut-out fasa kepala (SP default, --mod=mp untuk mod MP):
## hanya CutKepala dipaparkan; kepala lalai variasi 87 untuk lelaki dan
## perempuan; Aurora Helmet menukar kepala kepada helmet.png; item Aurora lain
## (Body, Shoe, Glove, Backpack) tiada kesan visual; kepala kekal beranimasi;
## pilihan kepala 81..90, simpan SP dan hantar MP kekal berfungsi; semasa
## mining/harvest hanya alat + kesan dipaparkan (tiada tangan, lengan, bahu
## atau glove) dan kepala cut-out/helmet kekal kelihatan; jetpack Aurora anak
## kepada kepala, muncul hanya dengan Backpack (Base tanpa api, Angkasa idle
## flame_idle loop, terbang flame_fly loop), sama untuk SP dan MP.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const PROKSI_PEMAIN := preload("res://server/proksi_pemain.gd")
const DIR_CUT := "res://assets/aurora/cutout/"
const NOD_LARANG := ["CutBadan", "CutBahuKiri", "CutBahuKanan", "CutKasutKiri",
	"CutKasutKanan", "CutBackpack", "CutApi"]

var lulus: bool = true
var mp_mode: bool = false
var _player: Node2D = null
var _vis: Node2D = null
var _cut: Node2D = null
var _sm: Node = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = mp_mode
	NetworkManager.mod_server = false
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _cut_spr(nama: String) -> Sprite2D:
	if _cut == null:
		return null
	return _cut.get_node_or_null(nama) as Sprite2D

func _jet(nod: Node2D = null) -> Sprite2D:
	var cut: Node2D = _cut
	if nod != null:
		var vis := nod.get_node_or_null("AuroraVisual") as Node2D
		cut = vis.get_node_or_null("CutoutVisual") as Node2D if vis != null else null
	if cut == null:
		return null
	var kp := cut.get_node_or_null("CutKepala") as Sprite2D
	if kp == null:
		return null
	return kp.get_node_or_null("JetpackAurora") as Sprite2D

func _perhati_jet(ms: int) -> Dictionary:
	var frame_set := {}
	var senarai: Array = []
	var tex_set := {}
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame
		var j := _jet()
		if j != null and j.visible:
			frame_set[j.frame] = true
			senarai.append(j.frame)
			tex_set[_nama_tex(j)] = true
	return {"frames": frame_set, "senarai": senarai, "tex": tex_set}

func _ada_loop(jangka: Dictionary) -> bool:
	var senarai: Array = jangka.get("senarai", [])
	if (jangka.get("frames", {}) as Dictionary).size() != 4:
		return false
	var berulang := false
	for i in range(1, senarai.size()):
		if senarai[i] != senarai[i - 1]:
			continue
		berulang = true
	# Pastikan semua 4 frame muncul lebih daripada sekali bila tempoh cukup.
	return berulang and senarai.size() >= 8

func _nama_tex(sp: Sprite2D) -> String:
	if sp == null or sp.texture == null:
		return ""
	return sp.texture.resource_path.get_file()

func _rambut_cut(cut: Node2D) -> Sprite2D:
	if cut == null:
		return null
	var kp := cut.get_node_or_null("CutKepala") as Sprite2D
	return kp.get_node_or_null("CutRambut") as Sprite2D if kp != null else null

func _hanya_kepala_cut(cut: Node2D, tex: String) -> bool:
	if cut == null:
		return false
	for nm in NOD_LARANG:
		var sp := cut.get_node_or_null(nm) as Sprite2D
		if sp != null and sp.visible:
			return false
	var kp := cut.get_node_or_null("CutKepala") as Sprite2D
	var rm := _rambut_cut(cut)
	if rm != null and rm.visible:
		return false
	return kp != null and kp.visible and _nama_tex(kp) == tex

func _hanya_kepala(tex: String) -> bool:
	return _hanya_kepala_cut(_cut, tex)

## Kotak siluet kepala cut-out (AABB ringkas ikut saiz tekstur dan skala).
func _kotak_kepala(kp: Sprite2D) -> Rect2:
	if kp == null or kp.texture == null:
		return Rect2()
	var saiz: Vector2 = kp.texture.get_size()
	var lebar: float = absf(saiz.x * kp.global_scale.x)
	var tinggi: float = absf(saiz.y * kp.global_scale.y)
	return Rect2(kp.global_position - Vector2(lebar, tinggi) * 0.5, Vector2(lebar, tinggi))

## Kotak alat dalam ruang dunia daripada bbox kandungan bingkai (piksel).
func _kotak_alat(sp: Sprite2D, kandungan: Rect2, saiz_bingkai: Vector2) -> Rect2:
	if sp == null:
		return Rect2()
	var sudut: Array = [
		kandungan.position,
		Vector2(kandungan.end.x, kandungan.position.y),
		kandungan.end,
		Vector2(kandungan.position.x, kandungan.end.y),
	]
	var minima := Vector2.INF
	var maksima := -Vector2.INF
	for p in sudut:
		var titik: Vector2 = sp.to_global((p as Vector2) - saiz_bingkai * 0.5 + sp.offset)
		minima = minima.min(titik)
		maksima = maksima.max(titik)
	return Rect2(minima, maksima - minima)

## Jarak antara dua kotak (0 bila bertindih).
func _jarak_kotak(a: Rect2, b: Rect2) -> Vector2:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy)

func _ke_angkasa() -> void:
	_sm.call("tukar_state", _sm.get_node("AngkasaState"))
	await _tunggu(120)

func _ke_base() -> void:
	_sm.call("tukar_state", _sm.get_node("BaseState"))
	await _tunggu(120)

func _set_jantina(j: String) -> void:
	EquipAuroraRef.set_jantina(_player, j)
	await _tunggu(60)

func _jalan() -> void:
	await _tunggu(60)
	# 1) Aset satu gambar setiap bahagian (fail lama dikekalkan).
	var jangka := {
		"kepala_lelaki.png": Vector2(963, 989),
		"kepala_perempuan.png": Vector2(963, 993),
		"helmet.png": Vector2(963, 989),
		"badan.png": Vector2(1060, 680),
		"bahu_kiri.png": Vector2(259, 391),
		"bahu_kanan.png": Vector2(273, 385),
		"kasut_kiri.png": Vector2(308, 558),
		"kasut_kanan.png": Vector2(308, 558),
		"backpack.png": Vector2(1100, 372),
		"api_kecil.png": Vector2(125, 39),
		"api_besar.png": Vector2(161, 144),
	}
	var aset_ok := true
	for n in jangka.keys():
		var t := load(DIR_CUT + str(n)) as Texture2D
		if t == null or t.get_size() != jangka[n]:
			aset_ok = false
			print("  aset salah: ", n)
	_semak(aset_ok and ResourceLoader.exists("res://assets/aurora/aurora_glove.png"),
		"K1: satu gambar setiap bahagian cut-out wujud dengan saiz betul")

	_player = ASTRO_SCENE.instantiate() as Node2D
	_player.name = "PemainCutout"
	_player.set_meta("local", true)
	add_child(_player)
	await _tunggu(120)
	_sm = _player.get_node_or_null("StateMachine")
	# Laluan sebenar permainan: AuroraVisual dipasang semasa spawn tanpa
	# sebarang meta jantina/gaya_cutout/kepala.
	EquipAuroraRef.pastikan_visual(_player)
	await _tunggu(120)
	_vis = _player.get_node_or_null("AuroraVisual") as Node2D
	_cut = _vis.get_node_or_null("CutoutVisual") as Node2D if _vis != null else null
	_semak(_vis != null and _cut != null and _cut.visible
		and not _player.has_meta("jantina") and not _player.has_meta("kepala")
		and EquipAuroraRef.gaya_cutout(_player),
		"K2: CutoutVisual aktif secara lalai tanpa set_jantina/set_kepala")
	if _cut == null:
		_selesai()
		return
	var spr_base := _player.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := _player.get_node_or_null("SpriteAngkasa") as Sprite2D
	var alat := _player.get_node_or_null("SpriteAlat") as Sprite2D
	var lombong := _player.get_node_or_null("SpriteLombong") as Sprite2D
	_semak(not spr_base.visible and spr_angkasa != null and alat != null and lombong != null,
		"K3: sprite asal penuh disembunyi, komponen alat wujud")
	_semak(_jet() != null and _jet().get_parent() == _cut_spr("CutKepala")
		and not _jet().visible,
		"K3b: JetpackAurora anak kepada CutKepala, tersembunyi tanpa Backpack")

	# 2) Pemain bogel: hanya kepala lalai 87, tiada badan/bahu/kasut/backpack/api.
	_semak(_hanya_kepala("kepala_87.png"),
		"K4: lalai tanpa item -> hanya kepala variasi 87, tiada gear/api")
	await _set_jantina("perempuan")
	_semak(_hanya_kepala("kepala_87.png"),
		"K5: perempuan -> kepala lalai 87 juga")
	await _set_jantina("lelaki")

	# 2b) Kepala variasi 81..90: pilihan berfungsi, lalai 87, 0/tidak sah
	#     kembali ke 87, Helmet Aurora mengatasi kepala variasi.
	var semua_var_ada := true
	for n in range(81, 91):
		var p_var := "res://assets/aurora/cutout/kepala_variasi/kepala_%d.png" % n
		var t_var := load(p_var) as Texture2D
		if t_var == null or t_var.get_width() <= 0 or t_var.get_height() <= 0 \
				or t_var.get_image().get_pixel(0, 0).a > 0.05:
			semua_var_ada = false
			print("  kepala variasi salah: ", p_var)
	_semak(semua_var_ada and EquipAuroraRef.kepala(_player) == 87
		and EquipAuroraRef.KEPALA_LALAI == 87
		and EquipAuroraRef.kepala_sah(81) == 81 and EquipAuroraRef.kepala_sah(90) == 90
		and EquipAuroraRef.kepala_sah(80) == 0 and EquipAuroraRef.kepala_sah(91) == 0,
		"K5b: 10 kepala variasi 81..90 wujud, lutsinar, lalai 87")
	var var_ok := true
	for n in range(81, 91):
		EquipAuroraRef.set_kepala(_player, n)
		await _tunggu(40)
		var kp_var := _cut_spr("CutKepala")
		if EquipAuroraRef.kepala(_player) != n or not _hanya_kepala("kepala_%d.png" % n):
			var_ok = false
			print("  kepala gagal: ", n, " -> ", _nama_tex(kp_var))
		else:
			var lebar_px: float = kp_var.scale.x * float(kp_var.texture.get_width())
			var tinggi_px: float = kp_var.scale.y * float(kp_var.texture.get_height())
			var muat: bool = lebar_px <= 963.0 * 0.2510431154381085 + 1.0 \
				and tinggi_px <= 989.0 * 0.2523219814241486 + 1.0 \
				and (absf(lebar_px - 963.0 * 0.2510431154381085) <= 1.0
					or absf(tinggi_px - 989.0 * 0.2523219814241486) <= 1.0)
			if absf(kp_var.scale.x - kp_var.scale.y) > 0.0001 or not muat:
				var_ok = false
				print("  skala kepala salah: ", n, " -> ", kp_var.scale)
	_semak(var_ok, "K5c: setiap kepala variasi menggantikan CutKepala dengan nisbah aspek betul")
	await _set_jantina("perempuan")
	EquipAuroraRef.set_kepala(_player, 87)
	await _tunggu(50)
	_semak(_hanya_kepala("kepala_87.png"),
		"K5d: kepala variasi 87 untuk perempuan")
	EquipAuroraRef.set_kepala(_player, 0)
	await _tunggu(50)
	_semak(EquipAuroraRef.kepala(_player) == 87 and _hanya_kepala("kepala_87.png"),
		"K5e: kepala 0 pulihkan kepala lalai 87")
	await _set_jantina("lelaki")
	EquipAuroraRef.set_kepala(_player, 99)
	await _tunggu(40)
	_semak(EquipAuroraRef.kepala(_player) == 87 and _hanya_kepala("kepala_87.png"),
		"K5f: nilai kepala tidak sah kekal kepala lalai 87")
	EquipAuroraRef.set_kepala(_player, 85)
	EquipAuroraRef.set_item(_player, "head", "item_0039")
	await _tunggu(60)
	_semak(_hanya_kepala("helmet.png"),
		"K5g: Aurora Helmet menggantikan kepala variasi dengan helmet")
	EquipAuroraRef.set_item(_player, "head", "")
	await _tunggu(60)
	_semak(_hanya_kepala("kepala_85.png"),
		"K5g2: tanggal Helmet -> kepala variasi pilihan (85) kembali")
	EquipAuroraRef.set_kepala(_player, 85)
	await _tunggu(60)
	var sudut_var := {}
	var akhir_kv := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < akhir_kv:
		await get_tree().process_frame
		if not _hanya_kepala("kepala_85.png"):
			sudut_var[999.0] = true
		var kpv := _cut_spr("CutKepala")
		if kpv != null and kpv.visible:
			sudut_var[snappedf(rad_to_deg(kpv.rotation - PI), 0.05)] = true
	_semak(sudut_var.size() >= 2 and not sudut_var.has(999.0),
		"K5h: kepala variasi beranimasi ikut frame asal (%s)" % str(sudut_var.keys()))
	EquipAuroraRef.set_kepala(_player, 0)
	await _tunggu(60)

	# 2c) Profil baharu: dua lapisan (kulit bawah + rambut atas) dengan tint,
	#     helmet tetap mengatasi, warna meta dikemas kini serta-merta, dan
	#     tiada gaya_rambut kembali ke kepala satu gambar lama.
	ProfilRef.pakai_ke_pemain(_player, {
		"jantina": "perempuan", "gaya_rambut": 97, "warna_kulit": 2, "warna_rambut": 4,
	})
	await _tunggu(120)
	var kp_l := _cut_spr("CutKepala")
	var rm_l := _rambut_cut(_cut)
	var mat_lk := kp_l.material as ShaderMaterial if kp_l != null else null
	var mat_lr := rm_l.material as ShaderMaterial if rm_l != null else null
	_semak(kp_l != null and kp_l.visible and _nama_tex(kp_l) == "kepala_97_kulit.png"
			and rm_l != null and rm_l.visible and rm_l.get_parent() == kp_l
			and _nama_tex(rm_l) == "kepala_97_rambut.png"
			and rm_l.position.is_equal_approx(Vector2.ZERO)
			and rm_l.scale.is_equal_approx(Vector2.ONE)
			and mat_lk != null and int(mat_lk.get_shader_parameter("mod_lapisan")) == 1
			and mat_lr != null and int(mat_lr.get_shader_parameter("mod_lapisan")) == 2
			and mat_lk.get_shader_parameter("warna_kulit") == ProfilRef.warna_kulit_ke(2)
			and mat_lk.get_shader_parameter("warna_rambut") == ProfilRef.warna_rambut_ke(4)
			and mat_lr.get_shader_parameter("warna_kulit") == ProfilRef.warna_kulit_ke(2)
			and mat_lr.get_shader_parameter("warna_rambut") == ProfilRef.warna_rambut_ke(4),
		"K5i: profil berlapis style 97 -> CutKepala kulit + CutRambut rambut ditint betul")
	EquipAuroraRef.set_item(_player, "head", "item_0039")
	await _tunggu(80)
	_semak(_hanya_kepala("helmet.png") and not rm_l.visible,
		"K5j: helmet mengatasi lapisan rambut")
	EquipAuroraRef.set_item(_player, "head", "")
	await _tunggu(80)
	_semak(kp_l.visible and _nama_tex(kp_l) == "kepala_97_kulit.png"
			and rm_l.visible and _nama_tex(rm_l) == "kepala_97_rambut.png",
		"K5k: tanggal helmet -> dua lapisan style 97 kembali")
	_player.set_meta("warna_kulit", 4)
	_player.set_meta("warna_rambut", 0)
	await _tunggu(100)
	mat_lk = kp_l.material as ShaderMaterial
	mat_lr = rm_l.material as ShaderMaterial
	_semak(mat_lk != null and mat_lr != null
			and mat_lk.get_shader_parameter("warna_kulit") == ProfilRef.warna_kulit_ke(4)
			and mat_lk.get_shader_parameter("warna_rambut") == ProfilRef.warna_rambut_ke(0)
			and mat_lr.get_shader_parameter("warna_kulit") == ProfilRef.warna_kulit_ke(4)
			and mat_lr.get_shader_parameter("warna_rambut") == ProfilRef.warna_rambut_ke(0),
		"K5l: tukar meta warna kulit/rambut kemas kini kedua-dua lapisan")
	_player.remove_meta("gaya_rambut")
	_player.remove_meta("warna_kulit")
	_player.remove_meta("warna_rambut")
	EquipAuroraRef.set_kepala(_player, 0)
	await _set_jantina("lelaki")
	await _tunggu(60)
	_semak(_hanya_kepala("kepala_87.png") and not rm_l.visible,
		"K5m: tanpa gaya_rambut kembali ke kepala satu gambar lama 87")

	# 3) Item Aurora lain tiada kesan visual: hanya kepala kekal.
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(80)
	_semak(_hanya_kepala("kepala_87.png"),
		"K6: Body sahaja -> tiada bahu Aurora, hanya kepala 87")
	EquipAuroraRef.set_slot_items(_player, {"leg": "item_0040"})
	await _tunggu(80)
	_semak(_hanya_kepala("kepala_87.png"),
		"K7: Shoe sahaja -> tiada kasut Aurora, hanya kepala 87")
	EquipAuroraRef.set_slot_items(_player, {"backpack": "item_0042"})
	await _tunggu(80)
	var j8 := _jet()
	_semak(_hanya_kepala("kepala_87.png") and j8 != null and j8.visible
		and _nama_tex(j8) == "jetpack_body.png" and j8.hframes == 1,
		"K8: Backpack sahaja di Base -> kepala 87 + jetpack badan, tiada api")
	EquipAuroraRef.set_slot_items(_player, {"hand": "item_0041"})
	await _tunggu(80)
	_semak(_hanya_kepala("kepala_87.png") and not _jet().visible,
		"K9: Glove sahaja -> tiada lapisan Aurora/jetpack, hanya kepala 87")
	EquipAuroraRef.set_slot_items(_player, {
		"body": "item_0038", "head": "item_0039", "leg": "item_0040",
		"hand": "item_0041", "backpack": "item_0042",
	})
	await _tunggu(80)
	_semak(_hanya_kepala("helmet.png") and _jet().visible
		and _nama_tex(_jet()) == "jetpack_body.png",
		"K9b: set penuh di Base -> kepala helmet + jetpack badan, tiada api")
	EquipAuroraRef.set_slot_items(_player, {})

	# 4) Jalan: hanya kepala, bergerak ikut frame asal; tiada gear.
	EquipAuroraRef.set_slot_items(_player, {
		"body": "item_0038", "leg": "item_0040", "backpack": "item_0042",
	})
	await _tunggu(80)
	var bersih_jalan := true
	var kepala_bergerak := false
	var pos_kepala0 := Vector2.ZERO
	var ada_kepala0 := false
	for _i in 70:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if not _hanya_kepala("kepala_87.png") or not _jet().visible \
				or _nama_tex(_jet()) != "jetpack_body.png":
			bersih_jalan = false
		var spkep := _cut_spr("CutKepala")
		if spkep != null and spkep.visible:
			if not ada_kepala0:
				ada_kepala0 = true
				pos_kepala0 = spkep.position
			elif not spkep.position.is_equal_approx(pos_kepala0):
				kepala_bergerak = true
	_semak(bersih_jalan, "K10: jalan dengan Body+Shoe+Backpack -> kepala + jetpack badan, tiada api/gear lain")
	_semak(kepala_bergerak, "K11: jalan -> kepala bergerak ikut frame asal")
	await _tunggu(360)

	# 5) Terbang dengan set penuh + Backpack: tiada api/backpack, hanya kepala.
	EquipAuroraRef.set_mask(_player, 31)
	await _ke_angkasa()
	_player.velocity = Vector2.ZERO
	await _tunggu(360)
	_semak(_hanya_kepala("helmet.png") and _jet().visible
		and _nama_tex(_jet()) == "flame_idle_sheet.png" and _jet().hframes == 4,
		"K12: terapung idle set penuh -> kepala helmet + jetpack flame_idle 4 frame")
	var kol_ang := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var kp_ang := _cut_spr("CutKepala")
	_semak(kol_ang != null and kp_ang != null
			and kol_ang.global_position.distance_to(kp_ang.global_position) <= 0.6
			and absf(angle_difference(kol_ang.global_rotation, spr_angkasa.global_rotation)) <= 0.05,
		"K28c: collision Angkasa ikut kedudukan dan putaran kepala")
	var idle_loop := await _perhati_jet(1300)
	_semak((idle_loop.get("tex", {}) as Dictionary).has("flame_idle_sheet.png")
		and _ada_loop(idle_loop),
		"K12b: angkasa idle -> flame_idle loop 4 frame (%s)" % str(idle_loop.get("senarai", [])))
	var api_tiada_sepanjang := true
	var sudut_awal := 0.0
	var ada_sudut := false
	var kepala_diam := true
	var fly_frames := {}
	var fly_list: Array = []
	for _i in 70:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if not _hanya_kepala("helmet.png"):
			api_tiada_sepanjang = false
		var jf := _jet()
		if jf == null or not jf.visible or _nama_tex(jf) != "flame_fly_sheet.png":
			api_tiada_sepanjang = false
		else:
			fly_frames[jf.frame] = true
			fly_list.append(jf.frame)
		var spkep := _cut_spr("CutKepala")
		if spkep != null and spkep.visible:
			var deg := snappedf(rad_to_deg(spkep.rotation), 0.05)
			if not ada_sudut:
				ada_sudut = true
				sudut_awal = deg
			elif not is_equal_approx(sudut_awal, deg):
				kepala_diam = false
	_semak(api_tiada_sepanjang,
		"K13: terapung_move set penuh -> kepala helmet + jetpack flame_fly sepanjang masa")
	_semak(kepala_diam and ada_sudut,
		"K14: terapung_move -> kepala (helmet) diam ikut frame asal")
	_semak(fly_frames.size() == 4 and _ada_loop({"frames": fly_frames, "senarai": fly_list}),
		"K14b: angkasa terbang -> flame_fly loop 4 frame (%s)" % str(fly_list))
	await _tunggu(360)
	_semak(_nama_tex(_jet()) == "flame_idle_sheet.png",
		"K14c: berhenti terbang -> jetpack kembali flame_idle")
	EquipAuroraRef.set_slot_items(_player, {"backpack": "item_0042", "body": "item_0038"})
	await _tunggu(120)
	_semak(_hanya_kepala("kepala_87.png") and not _cut_spr("CutApi").visible
		and _jet().visible and _nama_tex(_jet()) == "flame_idle_sheet.png",
		"K15: terapung tanpa Helmet -> kepala variasi 87 + jetpack flame_idle, CutApi lama tersembunyi")
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(100)
	_semak(not _jet().visible,
		"K15b: tanggal Backpack dalam Angkasa -> jetpack dan api hilang")
	EquipAuroraRef.set_slot_items(_player, {"backpack": "item_0042"})
	await _tunggu(100)
	_semak(_jet().visible and _nama_tex(_jet()) == "flame_idle_sheet.png",
		"K15c: pakai semula Backpack dalam Angkasa -> jetpack kembali")
	_player.velocity = Vector2.ZERO
	await _ke_base()
	await _tunggu(100)
	_semak(_jet().visible and _nama_tex(_jet()) == "jetpack_body.png"
		and (_jet().texture != _jet().get_script().T_API_IDLE
			and _jet().texture != _jet().get_script().T_API_FLY),
		"K16: kembali ke Base dengan Backpack -> jetpack badan sahaja, tiada api biru")

	# 5b) Collision pemain ikut siluet kepala cut-out (kepala 87 lalai):
	#     saiz dan pusat sama dengan kepala, berputar bersama kepala.
	await _tunggu(60)
	var kol := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var kapsul := kol.shape as CapsuleShape2D if kol != null else null
	var kp_kol := _cut_spr("CutKepala")
	if kp_kol != null and kp_kol.texture != null:
		var lebar_kepala: float = kp_kol.texture.get_width() * absf(kp_kol.global_scale.x)
		var tinggi_kepala: float = kp_kol.texture.get_height() * absf(kp_kol.global_scale.y)
		_semak(kapsul != null
				and absf(kapsul.radius * 2.0 - lebar_kepala) <= 0.25
				and absf(kapsul.height - tinggi_kepala) <= 0.25
				and kol.global_position.distance_to(kp_kol.global_position) <= 0.6,
			"K28: collision Base sepadan siluet kepala 87 (lebar %.2f/%.2f tinggi %.2f/%.2f)"
			% [kapsul.radius * 2.0 if kapsul != null else -1.0, lebar_kepala,
				kapsul.height if kapsul != null else -1.0, tinggi_kepala])
		spr_base.rotation = 0.9
		await _tunggu(80)
		_semak(kol.global_position.distance_to(kp_kol.global_position) <= 0.6
				and absf(angle_difference(kol.global_rotation, spr_base.global_rotation)) <= 0.05,
			"K28b: collision Base ikut kepala semasa berputar")
		spr_base.rotation = 0.0
		await _tunggu(80)

	# 6) Harvest dan lombong dengan set penuh: kepala/helmet cut-out kekal
	#    kelihatan; alat + kesan sahaja, tiada tangan, lengan, bahu atau glove.
	EquipAuroraRef.set_mask(_player, 31)
	await _tunggu(80)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(180)
	var g_h := alat.get_node_or_null("AuroraGloveHarvest") as Sprite2D
	var g_l := lombong.get_node_or_null("AuroraGloveLombong") as Sprite2D
	var spr_base_c := _player.get_node_or_null("SpriteBase") as Sprite2D
	var bersih_h := g_h != null and not g_h.visible \
		and alat.visible and _nama_tex(alat) == "pickaxe_swing_base_alat.png" \
		and spr_base_c != null and not spr_base_c.visible \
		and _hanya_kepala("helmet.png") and _jet().visible \
		and _nama_tex(_jet()) == "jetpack_body.png"
	var akhir_h := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < akhir_h:
		await get_tree().process_frame
		if not _hanya_kepala("helmet.png") or (g_h != null and g_h.visible) \
				or not alat.visible or _nama_tex(alat) != "pickaxe_swing_base_alat.png" \
				or not _jet().visible or _nama_tex(_jet()) != "jetpack_body.png":
			bersih_h = false
	_semak(bersih_h,
		"K21: harvest Base set penuh -> kepala helmet + jetpack badan kekal, kapak + kesan sahaja, tiada tangan/glove")
	var kotak_kh := _kotak_kepala(_cut_spr("CutKepala"))
	var kotak_ah := _kotak_alat(alat, Rect2(5, 226, 95, 391), Vector2(400, 620))
	_semak(_jarak_kotak(kotak_ah, kotak_kh).length() <= 0.6
			and kotak_ah.get_center().distance_to(kotak_kh.get_center()) <= 7.0,
		"K21c: kapak Base rapat dengan kepala (jarak pusat %.2f px)" % kotak_ah.get_center().distance_to(kotak_kh.get_center()))
	_player.remove_meta("harvest_aktif")
	await _tunggu(160)
	_semak(_hanya_kepala("helmet.png"),
		"K21b: selepas harvest Base -> kepala helmet kekal")
	await _ke_angkasa()
	_player.set_meta("sentuh_meteorit", "123")
	await _tunggu(180)
	var bersih_m := g_l != null and not g_l.visible \
		and lombong.visible and _nama_tex(lombong) == "td_sheet_atas_alat.png" \
		and _hanya_kepala("helmet.png") and _jet().visible
	var akhir_m := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < akhir_m:
		await get_tree().process_frame
		if not _hanya_kepala("helmet.png") or (g_l != null and g_l.visible) \
				or not lombong.visible or _nama_tex(lombong) != "td_sheet_atas_alat.png" \
				or not _jet().visible:
			bersih_m = false
	_semak(bersih_m,
		"K22: mining Angkasa set penuh -> kepala helmet + jetpack kekal, gerudi + kesan sahaja, tiada tangan/glove")
	var kotak_km := _kotak_kepala(_cut_spr("CutKepala"))
	var kotak_am := _kotak_alat(lombong, Rect2(41, 5, 90, 115), Vector2(160, 192))
	_semak(_jarak_kotak(kotak_am, kotak_km).length() <= 0.6
			and kotak_am.get_center().distance_to(kotak_km.get_center()) <= 3.0,
		"K22b: gerudi rapat dengan kepala (jarak pusat %.2f px)" % kotak_am.get_center().distance_to(kotak_km.get_center()))
	_player.remove_meta("sentuh_meteorit")
	await _tunggu(160)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(180)
	_semak(_hanya_kepala("helmet.png") and g_h != null and not g_h.visible
		and alat.visible and _nama_tex(alat) == "pickaxe_swing_space_alat.png"
		and _jet().visible,
		"K23: harvest Angkasa set penuh -> kepala helmet + jetpack kekal, kapak + kesan sahaja, tiada tangan/glove")
	var kotak_ka := _kotak_kepala(_cut_spr("CutKepala"))
	var kotak_aa := _kotak_alat(alat, Rect2(5, 226, 95, 391), Vector2(400, 620))
	_semak(_jarak_kotak(kotak_aa, kotak_ka).length() <= 0.6
			and kotak_aa.get_center().distance_to(kotak_ka.get_center()) <= 7.0,
		"K23b: kapak Angkasa rapat dengan kepala (jarak pusat %.2f px)" % kotak_aa.get_center().distance_to(kotak_ka.get_center()))
	_player.remove_meta("harvest_aktif")
	await _tunggu(160)
	await _ke_base()

	# 7) Pemain kedua: lalai kepala 87 tanpa meta, body tiada kesan, perempuan
	#    juga kepala 87.
	var player2 := ASTRO_SCENE.instantiate() as Node2D
	player2.name = "PemainCutout2"
	add_child(player2)
	await _tunggu(80)
	EquipAuroraRef.pastikan_visual(player2)
	EquipAuroraRef.set_slot_items(player2, {"body": "item_0038"})
	await _tunggu(100)
	var vis2 := player2.get_node_or_null("AuroraVisual") as Node2D
	var cut2 := vis2.get_node_or_null("CutoutVisual") as Node2D if vis2 != null else null
	_semak(cut2 != null and cut2.visible and _hanya_kepala_cut(cut2, "kepala_87.png"),
		"K24a: pemain kedua tanpa meta -> hanya kepala 87, body tiada kesan")
	EquipAuroraRef.set_jantina(player2, "perempuan")
	await _tunggu(80)
	_semak(_hanya_kepala_cut(cut2, "kepala_87.png"),
		"K24b: pemain kedua perempuan -> kepala 87 juga")
	player2.queue_free()

	# 8) MP: pemain jauh ikut snapshot kepala (lalai 87 bila tiada/tidak sah);
	#    item lain tiada kesan visual.
	var se_aktif_asal: bool = NetworkManager.aktif
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	var ibu_jauh := Node2D.new()
	add_child(ibu_jauh)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu_jauh.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorldCutout"
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	ibu_jauh.add_child(mw)
	await _tunggu(40)
	var data_jauh := {
		"7": {
			"x": 130.0, "y": 120.0, "state": "base", "rot": 0.0, "rot_visual": 0.0,
			"nama": "Rakan", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}, "aurora": 0, "peralatan": {},
		},
	}
	mw.call("_on_world_update", data_jauh)
	await _tunggu(120)
	var jauh = mw.get("_pemain_jauh").get("7") as Node2D
	var vis_j := jauh.get_node_or_null("AuroraVisual") if jauh != null else null
	var cut_j := vis_j.get_node_or_null("CutoutVisual") if vis_j != null else null
	_semak(cut_j != null and cut_j.visible and EquipAuroraRef.kepala(jauh) == 87
		and _hanya_kepala_cut(cut_j, "kepala_87.png"),
		"K26a: pemain jauh MP tanpa kepala snapshot -> lalai 87")
	var data_jauh2 := data_jauh.duplicate(true)
	data_jauh2["7"]["jantina"] = "perempuan"
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.jantina(jauh) == "perempuan"
		and _hanya_kepala_cut(cut_j, "kepala_87.png"),
		"K26b: pemain jauh MP perempuan -> kepala 87")
	var data_jauh3 := data_jauh.duplicate(true)
	data_jauh3["7"]["kepala"] = 83
	mw.call("_on_world_update", data_jauh3)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.kepala(jauh) == 83
		and _hanya_kepala_cut(cut_j, "kepala_83.png"),
		"K26c: pemain jauh MP ikut kepala snapshot (83)")
	var data_jauh4 := data_jauh.duplicate(true)
	data_jauh4["7"]["jantina"] = "perempuan"
	data_jauh4["7"]["kepala"] = 999
	data_jauh4["7"]["peralatan"] = {"body": "item_0038", "leg": "item_0040"}
	mw.call("_on_world_update", data_jauh4)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.kepala(jauh) == 87
		and _hanya_kepala_cut(cut_j, "kepala_87.png") and not _jet(jauh).visible,
		"K26d: kepala tidak sah jatuh balik ke lalai 87; item lain tiada kesan")
	# Profil kepala berlapis dalam snapshot MP (gaya_rambut + warna).
	var data_jauh_profil := data_jauh.duplicate(true)
	data_jauh_profil["7"]["jantina"] = "perempuan"
	data_jauh_profil["7"]["gaya_rambut"] = 97
	data_jauh_profil["7"]["warna_kulit"] = 2
	data_jauh_profil["7"]["warna_rambut"] = 4
	data_jauh_profil["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh_profil)
	await _tunggu(140)
	var kp_jmp := cut_j.get_node_or_null("CutKepala") as Sprite2D if cut_j != null else null
	var rm_jmp := _rambut_cut(cut_j)
	var mat_jk := kp_jmp.material as ShaderMaterial if kp_jmp != null else null
	var mat_jr := rm_jmp.material as ShaderMaterial if rm_jmp != null else null
	_semak(jauh != null and EquipAuroraRef.jantina(jauh) == "perempuan"
			and int(jauh.get_meta("gaya_rambut", 0)) == 97
			and int(jauh.get_meta("warna_kulit", -1)) == 2
			and int(jauh.get_meta("warna_rambut", -1)) == 4
			and kp_jmp != null and kp_jmp.visible and _nama_tex(kp_jmp) == "kepala_97_kulit.png"
			and rm_jmp != null and rm_jmp.visible and _nama_tex(rm_jmp) == "kepala_97_rambut.png"
			and mat_jk != null and int(mat_jk.get_shader_parameter("mod_lapisan")) == 1
			and mat_jr != null and int(mat_jr.get_shader_parameter("mod_lapisan")) == 2
			and mat_jk.get_shader_parameter("warna_kulit") == ProfilRef.warna_kulit_ke(2)
			and mat_jr.get_shader_parameter("warna_rambut") == ProfilRef.warna_rambut_ke(4),
		"K26e: pemain jauh MP ikut snapshot gaya_rambut 97 + warna lapisan")
	var data_jauh5 := data_jauh.duplicate(true)
	data_jauh5["7"]["peralatan"] = {"backpack": "item_0042"}
	mw.call("_on_world_update", data_jauh5)
	await _tunggu(140)
	_semak(jauh != null and _jet(jauh) != null and _jet(jauh).visible
		and _jet(jauh).get_parent() == (cut_j.get_node("CutKepala") as Sprite2D)
		and _nama_tex(_jet(jauh)) == "jetpack_body.png",
		"K27a: pemain jauh MP Base dengan Backpack -> jetpack badan anak CutKepala, tiada api")
	var data_jauh6 := data_jauh5.duplicate(true)
	data_jauh6["7"]["state"] = "angkasa"
	mw.call("_on_world_update", data_jauh6)
	await _tunggu(240)
	_semak(_jet(jauh).visible and _nama_tex(_jet(jauh)) == "flame_idle_sheet.png",
		"K27b: pemain jauh MP Angkasa idle -> jetpack flame_idle")
	var data_gerak := data_jauh6.duplicate(true)
	for i in 30:
		data_gerak["7"]["x"] = float(data_gerak["7"]["x"]) + 3.0
		mw.call("_on_world_update", data_gerak)
		await get_tree().process_frame
	var jauh_fly_ok: bool = _jet(jauh) != null and _jet(jauh).visible \
		and _nama_tex(_jet(jauh)) == "flame_fly_sheet.png"
	_semak(jauh_fly_ok,
		"K27c: pemain jauh MP Angkasa bergerak -> jetpack flame_fly")
	await _tunggu(1000)
	_semak(_nama_tex(_jet(jauh)) == "flame_idle_sheet.png",
		"K27d: pemain jauh MP berhenti -> jetpack kembali flame_idle")
	var data_jauh7 := data_jauh.duplicate(true)
	data_jauh7["7"]["state"] = "base"
	data_jauh7["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh7)
	await _tunggu(140)
	_semak(_jet(jauh) != null and not _jet(jauh).visible,
		"K27e: pemain jauh MP tanpa Backpack -> jetpack dan api hilang")
	var kol_j := jauh.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var kp_j := cut_j.get_node_or_null("CutKepala") as Sprite2D if cut_j != null else null
	var kol_l := _player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var kapsul_l := kol_l.shape as CapsuleShape2D if kol_l != null else null
	var kapsul_j := kol_j.shape as CapsuleShape2D if kol_j != null else null
	await _tunggu(80)
	_semak(kapsul_l != null and kapsul_j != null and kp_j != null and kp_j.visible
			and absf(kapsul_j.radius - kapsul_l.radius) <= 0.001
			and absf(kapsul_j.height - kapsul_l.height) <= 0.001
			and kol_j.global_position.distance_to(kp_j.global_position) <= 0.6,
		"K28d: collision pemain jauh MP sama saiz dan ikut kepala")
	var proksi = PROKSI_PEMAIN.new()
	add_child(proksi)
	await _tunggu(30)
	var kol_p := proksi.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var kapsul_p := kol_p.shape as CapsuleShape2D if kol_p != null else null
	_semak(kapsul_p != null and kapsul_l != null
			and absf(kapsul_p.radius - kapsul_l.radius) <= 0.001
			and absf(kapsul_p.height - kapsul_l.height) <= 0.001,
		"K28e: proksi pemain server guna saiz collision kepala yang sama")
	proksi.queue_free()
	ibu_jauh.queue_free()
	await _tunggu(60)
	NetworkManager.aktif = se_aktif_asal

	# 9) Mod frame-swap lama masih boleh dipilih dengan gaya_cutout=false.
	EquipAuroraRef.set_gaya_cutout(_player, false)
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(120)
	_semak(not _cut.visible and spr_base.visible and not _vis.visible
		and not EquipAuroraRef.gaya_cutout(_player),
		"K25: gaya_cutout=false pulihkan mod frame-swap lama")
	EquipAuroraRef.set_gaya_cutout(_player, true)
	_selesai()

func _selesai() -> void:
	EquipAuroraRef.set_slot_items(_player, {}) if _player != null else null
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
