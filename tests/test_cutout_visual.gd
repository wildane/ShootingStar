extends Node2D

## Ujian headless sistem cut-out astronaut lelaki/perempuan (SP default,
## --mod=mp untuk mod MP): satu gambar setiap bahagian, state idle/jalan/
## terapung/lombong/harvest, satu item/campuran/set penuh, dan peraturan
## tiada Backpack = tiada api jetpack.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const DIR_CUT := "res://assets/aurora/cutout/"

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

func _nama_tex(sp: Sprite2D) -> String:
	if sp == null or sp.texture == null:
		return ""
	return sp.texture.resource_path.get_file()

func _ada(nama: String) -> bool:
	var sp := _cut_spr(nama)
	return sp != null and sp.visible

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
	# 1) Aset satu gambar setiap bahagian.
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
	# sebarang meta jantina/gaya_cutout.
	EquipAuroraRef.pastikan_visual(_player)
	await _tunggu(120)
	_vis = _player.get_node_or_null("AuroraVisual") as Node2D
	_cut = _vis.get_node_or_null("CutoutVisual") as Node2D if _vis != null else null
	_semak(_vis != null and _cut != null and _cut.visible
		and not _player.has_meta("jantina")
		and EquipAuroraRef.gaya_cutout(_player),
		"K2: CutoutVisual aktif secara lalai tanpa set_jantina")
	if _cut == null:
		_selesai()
		return
	var spr_base := _player.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := _player.get_node_or_null("SpriteAngkasa") as Sprite2D
	var alat := _player.get_node_or_null("SpriteAlat") as Sprite2D
	var lombong := _player.get_node_or_null("SpriteLombong") as Sprite2D
	_semak(not spr_base.visible and spr_angkasa != null and alat != null and lombong != null,
		"K3: sprite asal penuh disembunyi, komponen alat wujud")

	# 2) Bogel lelaki/perempuan: kepala manusia + badan sahaja, tiada api.
	_semak(_ada("CutKepala") and _nama_tex(_cut_spr("CutKepala")) == "kepala_lelaki.png"
		and _ada("CutBadan") and not _ada("CutBahuKiri") and not _ada("CutBahuKanan")
		and not _ada("CutKasutKiri") and not _ada("CutKasutKanan")
		and not _ada("CutBackpack") and not _ada("CutApi"),
		"K4: lalai lelaki tanpa item -> kepala lelaki + badan, tiada api/gear")
	await _set_jantina("perempuan")
	_semak(_ada("CutKepala") and _nama_tex(_cut_spr("CutKepala")) == "kepala_perempuan.png",
		"K5: perempuan -> kepala perempuan")
	await _set_jantina("lelaki")

	# 2b) Kepala variasi 81..90: menggantikan kepala asas untuk kedua-dua
	#     jantina, kekal beranimasi, dan kembali ke kepala asas bila 0.
	var semua_var_ada := true
	for n in range(81, 91):
		var p_var := "res://assets/aurora/cutout/kepala_variasi/kepala_%d.png" % n
		var t_var := load(p_var) as Texture2D
		if t_var == null or t_var.get_width() <= 0 or t_var.get_height() <= 0 \
				or t_var.get_image().get_pixel(0, 0).a > 0.05:
			semua_var_ada = false
			print("  kepala variasi salah: ", p_var)
	_semak(semua_var_ada and EquipAuroraRef.kepala(_player) == 0
		and EquipAuroraRef.kepala_sah(81) == 81 and EquipAuroraRef.kepala_sah(90) == 90
		and EquipAuroraRef.kepala_sah(80) == 0 and EquipAuroraRef.kepala_sah(91) == 0,
		"K5b: 10 kepala variasi 81..90 wujud, lutsinar, lalai 0")
	var var_ok := true
	for n in range(81, 91):
		EquipAuroraRef.set_kepala(_player, n)
		await _tunggu(40)
		var kp_var := _cut_spr("CutKepala")
		if EquipAuroraRef.kepala(_player) != n or kp_var == null or not kp_var.visible \
				or _nama_tex(kp_var) != "kepala_%d.png" % n:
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
	_semak(_nama_tex(_cut_spr("CutKepala")) == "kepala_87.png",
		"K5d: kepala variasi 87 untuk perempuan")
	EquipAuroraRef.set_kepala(_player, 0)
	await _tunggu(50)
	_semak(EquipAuroraRef.kepala(_player) == 0
		and _nama_tex(_cut_spr("CutKepala")) == "kepala_perempuan.png",
		"K5e: kepala 0 pulihkan kepala perempuan asas")
	await _set_jantina("lelaki")
	EquipAuroraRef.set_kepala(_player, 99)
	await _tunggu(40)
	_semak(EquipAuroraRef.kepala(_player) == 0
		and _nama_tex(_cut_spr("CutKepala")) == "kepala_lelaki.png",
		"K5f: nilai kepala tidak sah kekal kepala asas")
	EquipAuroraRef.set_kepala(_player, 85)
	EquipAuroraRef.set_item(_player, "head", "item_0039")
	await _tunggu(60)
	_semak(_nama_tex(_cut_spr("CutKepala")) == "helmet.png",
		"K5g: Aurora Helmet mengatasi kepala variasi")
	EquipAuroraRef.set_slot_items(_player, {})
	EquipAuroraRef.set_kepala(_player, 85)
	await _tunggu(60)
	var sudut_var := {}
	var akhir_kv := Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < akhir_kv:
		await get_tree().process_frame
		var kpv := _cut_spr("CutKepala")
		if kpv != null and kpv.visible:
			sudut_var[snappedf(rad_to_deg(kpv.rotation - PI), 0.05)] = true
	_semak(sudut_var.size() >= 2,
		"K5h: kepala variasi beranimasi ikut frame asal (%s)" % str(sudut_var.keys()))
	EquipAuroraRef.set_kepala(_player, 0)
	await _tunggu(60)

	# 3) Satu item, campuran dan set penuh.
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(80)
	_semak(_ada("CutBahuKiri") and _ada("CutBahuKanan")
		and _nama_tex(_cut_spr("CutBahuKiri")) == "bahu_kiri.png"
		and _nama_tex(_cut_spr("CutBahuKanan")) == "bahu_kanan.png"
		and _nama_tex(_cut_spr("CutKepala")) == "kepala_lelaki.png"
		and not _ada("CutKasutKiri") and not _ada("CutBackpack"),
		"K6: Body sahaja -> dua bahu Aurora, kepala manusia kekal")
	EquipAuroraRef.set_slot_items(_player, {"leg": "item_0040"})
	await _tunggu(80)
	_semak(_ada("CutKasutKiri") and _ada("CutKasutKanan")
		and _nama_tex(_cut_spr("CutKasutKiri")) == "kasut_kiri.png"
		and _nama_tex(_cut_spr("CutKasutKanan")) == "kasut_kanan.png"
		and not _ada("CutBahuKiri"),
		"K7: Shoe sahaja -> dua kasut Aurora, gear lain tiada")
	EquipAuroraRef.set_slot_items(_player, {"backpack": "item_0042", "head": "item_0039"})
	await _tunggu(80)
	_semak(_ada("CutBackpack") and _nama_tex(_cut_spr("CutBackpack")) == "backpack.png"
		and _nama_tex(_cut_spr("CutKepala")) == "helmet.png"
		and not _ada("CutApi"),
		"K8: Backpack+Helmet -> backpack dan helmet Aurora, api tersorok di Base")
	EquipAuroraRef.set_slot_items(_player, {
		"body": "item_0038", "head": "item_0039", "leg": "item_0040",
		"hand": "item_0041", "backpack": "item_0042",
	})
	await _tunggu(80)
	_semak(_ada("CutBahuKiri") and _ada("CutBahuKanan") and _ada("CutKasutKiri")
		and _ada("CutKasutKanan") and _ada("CutBackpack") and _ada("CutKepala")
		and _nama_tex(_cut_spr("CutKepala")) == "helmet.png",
		"K9: set penuh -> semua bahagian cut-out kelihatan")

	# 4) Jalan: kasut tunjuk/sorok bergilir dan berputar; kepala beranimasi.
	var kasut_kiri := false
	var kasut_kanan := false
	var kasut_putar := false
	var kepala_bergerak := false
	var pos_kepala0 := Vector2.ZERO
	var ada_kepala0 := false
	for _i in 70:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		var lk := _ada("CutKasutKiri")
		var rk := _ada("CutKasutKanan")
		if lk and not rk:
			kasut_kiri = true
		elif rk and not lk:
			kasut_kanan = true
		if lk or rk:
			var spk := _cut_spr("CutKasutKiri") if lk else _cut_spr("CutKasutKanan")
			if spk != null and absf(rad_to_deg(spk.rotation - PI)) >= 20.0:
				kasut_putar = true
		var spkep := _cut_spr("CutKepala")
		if spkep != null:
			if not ada_kepala0:
				ada_kepala0 = true
				pos_kepala0 = spkep.position
			elif not spkep.position.is_equal_approx(pos_kepala0):
				kepala_bergerak = true
	_semak(kasut_kiri and kasut_kanan and kasut_putar,
		"K10: jalan -> kasut kiri/kanan bergilir dan berputar")
	_semak(kepala_bergerak, "K11: jalan -> kepala bergerak ikut frame asal")
	await _tunggu(360)

	# 5) Terbang tanpa Backpack: tiada api, tak kira idle atau gerak; kaki hilang
	#    masa terapung_move; bahu/helmet diam masa terapung_move.
	EquipAuroraRef.set_slot_items(_player, {
		"body": "item_0038", "head": "item_0039", "leg": "item_0040",
	})
	await _ke_angkasa()
	_player.velocity = Vector2.ZERO
	await _tunggu(360)
	_semak(not _ada("CutApi") and not _ada("CutBackpack"),
		"K12: terapung idle tanpa Backpack -> tiada api")
	var api_tiada_sepanjang := true
	for _i in 70:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if _ada("CutApi"):
			api_tiada_sepanjang = false
	_semak(api_tiada_sepanjang, "K13: terbang tanpa Backpack -> tiada api sepanjang masa")
	var kaki_hilang := not _ada("CutKasutKiri") and not _ada("CutKasutKanan")
	var sudut_awal: Dictionary = {}
	var diam_bahu := true
	for _i in 40:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		for nm in ["CutBahuKiri", "CutBahuKanan", "CutKepala", "CutBackpack"]:
			var sp := _cut_spr(nm)
			if sp != null and sp.visible:
				var deg := snappedf(rad_to_deg(sp.rotation), 0.05)
				if not sudut_awal.has(nm):
					sudut_awal[nm] = deg
				elif not is_equal_approx(float(sudut_awal[nm]), deg):
					diam_bahu = false
	_semak(kaki_hilang, "K14: terapung_move -> kasut disembunyi")
	_semak(diam_bahu and sudut_awal.has("CutBahuKiri") and sudut_awal.has("CutKepala"),
		"K15: terapung_move -> bahu dan helmet diam")

	# 6) Terbang dengan Backpack: api kecil masa idle, api panjang beranimasi
	#    masa gerak; bahu/backpack/helmet kekal diam.
	EquipAuroraRef.set_slot_items(_player, {
		"body": "item_0038", "head": "item_0039", "leg": "item_0040",
		"backpack": "item_0042",
	})
	await _tunggu(80)
	_player.velocity = Vector2.ZERO
	_player.global_position = _player.global_position
	await _tunggu(420)
	var api := _cut_spr("CutApi")
	_semak(api != null and api.visible and _nama_tex(api) == "api_kecil.png"
		and _ada("CutKasutKiri") and _ada("CutKasutKanan"),
		"K16: terapung idle dengan Backpack -> api kecil, kasut kembali")
	var bentuk_api := {}
	var sudut_statis := {}
	var statis_ok := true
	for _i in 80:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if api != null and api.visible:
			var kunci := "%s|%s|%s" % [str(api.scale.snapped(Vector2(0.01, 0.01))),
				str(snappedf(rad_to_deg(api.rotation), 0.1)), str(api.position.snapped(Vector2(0.1, 0.1)))]
			bentuk_api[kunci] = true
		for nm in ["CutBahuKiri", "CutBackpack", "CutKepala"]:
			var sp := _cut_spr(nm)
			if sp != null and sp.visible:
				var deg := snappedf(rad_to_deg(sp.rotation), 0.05)
				if not sudut_statis.has(nm):
					sudut_statis[nm] = deg
				elif not is_equal_approx(float(sudut_statis[nm]), deg):
					statis_ok = false
	_semak(api != null and api.visible and _nama_tex(api) == "api_besar.png"
		and bentuk_api.size() >= 3,
		"K17: terapung_move dengan Backpack -> api panjang beranimasi (%d bentuk)" % bentuk_api.size())
	_semak(statis_ok and sudut_statis.has("CutBahuKiri") and sudut_statis.has("CutKepala")
		and not _ada("CutKasutKiri") and not _ada("CutKasutKanan"),
		"K18: api bergerak, bahu/helmet/backpack diam, tiada kaki")
	_player.velocity = Vector2.ZERO
	await _tunggu(420)
	_semak(api != null and api.visible and _nama_tex(api) == "api_kecil.png",
		"K19: kembali terapung idle -> api kecil semula")
	# Tanggal Backpack -> api terus hilang walaupun masih terapung.
	EquipAuroraRef.set_item(_player, "backpack", "")
	await _tunggu(80)
	_semak(not _ada("CutApi"), "K20: tanggal Backpack masa terapung -> api hilang")

	# 7) Harvest dan lombong (Base dan Angkasa) dengan set penuh.
	EquipAuroraRef.set_mask(_player, 31)
	await _ke_base()
	_player.set_meta("harvest_aktif", true)
	await _tunggu(180)
	var g_h := alat.get_node_or_null("AuroraGloveHarvest") as Sprite2D
	var offset_badan := {}
	var akhir_h := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < akhir_h:
		await get_tree().process_frame
		var spb := _cut_spr("CutBadan")
		if spb != null and spb.visible:
			offset_badan[Vector2i(roundi(spb.position.x), roundi(spb.position.y))] = true
	_semak(_ada("CutBahuKiri") and _ada("CutKepala") and _ada("CutBackpack")
		and _ada("CutKasutKiri") and not _ada("CutApi") and offset_badan.size() >= 2
		and g_h != null and g_h.visible,
		"K21: harvest Base -> badan beranimasi, gear kekal, glove nampak, tiada api")
	_player.remove_meta("harvest_aktif")
	await _tunggu(160)
	_player.set_meta("lombong_aktif", true)
	await _tunggu(180)
	_semak(_ada("CutBahuKiri") and _ada("CutKepala") and not _ada("CutKasutKiri")
		and not _ada("CutKasutKanan") and not _ada("CutApi"),
		"K22: lombong Base -> gear kekal, kasut tiada, tiada api")
	_player.remove_meta("lombong_aktif")
	await _tunggu(160)
	await _ke_angkasa()
	_player.set_meta("harvest_aktif", true)
	await _tunggu(180)
	_semak(_ada("CutBahuKiri") and _ada("CutKepala")
		and not _ada("CutKasutKiri") and not _ada("CutKasutKanan")
		and not _ada("CutApi"),
		"K23: harvest Angkasa -> gear kekal, kasut tiada, tiada api")
	_player.remove_meta("harvest_aktif")
	await _tunggu(160)
	await _ke_base()

	# 8) Pemain kedua: lalai lelaki tanpa meta, kemudian tukar perempuan.
	var player2 := ASTRO_SCENE.instantiate() as Node2D
	player2.name = "PemainCutout2"
	add_child(player2)
	await _tunggu(80)
	EquipAuroraRef.pastikan_visual(player2)
	EquipAuroraRef.set_slot_items(player2, {"body": "item_0038"})
	await _tunggu(100)
	var vis2 := player2.get_node_or_null("AuroraVisual") as Node2D
	var cut2 := vis2.get_node_or_null("CutoutVisual") as Node2D if vis2 != null else null
	var sep2 := cut2.get_node_or_null("CutKepala") as Sprite2D if cut2 != null else null
	var bahu2 := cut2.get_node_or_null("CutBahuKiri") as Sprite2D if cut2 != null else null
	_semak(cut2 != null and cut2.visible and sep2 != null and sep2.visible
		and _nama_tex(sep2) == "kepala_lelaki.png"
		and bahu2 != null and bahu2.visible,
		"K24a: pemain kedua tanpa jantina -> cut-out lalai lelaki + gear")
	EquipAuroraRef.set_jantina(player2, "perempuan")
	await _tunggu(80)
	_semak(_nama_tex(sep2) == "kepala_perempuan.png",
		"K24b: pemain kedua perempuan -> kepala perempuan")
	player2.queue_free()

	# 9) MP: pemain jauh guna cut-out; snapshot tiada jantina = lelaki,
	#    snapshot dengan jantina = ikut jantina.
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
			"lombong": {"hidup": false}, "suit": false, "aurora": 0, "peralatan": {},
		},
	}
	mw.call("_on_world_update", data_jauh)
	await _tunggu(120)
	var jauh = mw.get("_pemain_jauh").get("7") as Node2D
	var vis_j := jauh.get_node_or_null("AuroraVisual") if jauh != null else null
	var cut_j := vis_j.get_node_or_null("CutoutVisual") if vis_j != null else null
	var kep_j := cut_j.get_node_or_null("CutKepala") as Sprite2D if cut_j != null else null
	_semak(cut_j != null and cut_j.visible and kep_j != null and kep_j.visible
		and _nama_tex(kep_j) == "kepala_lelaki.png",
		"K26a: pemain jauh MP tanpa jantina snapshot -> cut-out fallback lelaki")
	var data_jauh2 := data_jauh.duplicate(true)
	data_jauh2["7"]["jantina"] = "perempuan"
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.jantina(jauh) == "perempuan"
		and kep_j != null and _nama_tex(kep_j) == "kepala_perempuan.png",
		"K26b: pemain jauh MP ikut jantina snapshot (perempuan)")
	var data_jauh3 := data_jauh.duplicate(true)
	data_jauh3["7"]["kepala"] = 87
	mw.call("_on_world_update", data_jauh3)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.kepala(jauh) == 87
		and kep_j != null and _nama_tex(kep_j) == "kepala_87.png",
		"K26c: pemain jauh MP ikut kepala snapshot (87)")
	var data_jauh4 := data_jauh.duplicate(true)
	data_jauh4["7"]["jantina"] = "perempuan"
	data_jauh4["7"]["kepala"] = 999
	mw.call("_on_world_update", data_jauh4)
	await _tunggu(100)
	_semak(jauh != null and EquipAuroraRef.kepala(jauh) == 0
		and kep_j != null and _nama_tex(kep_j) == "kepala_perempuan.png",
		"K26d: kepala tidak sah jatuh balik ke kepala asas ikut jantina")
	ibu_jauh.queue_free()
	await _tunggu(60)
	NetworkManager.aktif = se_aktif_asal

	# 10) Mod frame-swap lama masih boleh dipilih dengan gaya_cutout=false.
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
