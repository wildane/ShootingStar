extends Node2D

## Ujian headless set peralatan Aurora (SP default, --mod=mp untuk mod MP):
## - Aset Aurora + ikon UI ada dalam repo dengan saiz betul.
## - Data 5 item Aurora (Body/Head/Leg/Hand/Backpack) dan ikon UI sepadan.
## - Satu item sahaja dipakai: hanya bahagian item itu bertukar pada pemain
##   (baju = bahu kiri/kanan sahaja, helmet = helmet sahaja, kasut = kasut
##   kiri/kanan sahaja, backpack = backpack sahaja, glove = tangan animasi).
## - Lapisan ikut sprite aktif (SpriteBase / SpriteAngkasa) dan state pemain.
## - UI Equipment: 5 slot, item Aurora dipapar dengan ikon masing-masing,
##   butang Equip/Unequip dan double-tap berfungsi.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")
const DIR_ASET := "res://assets/aurora/"
const PART_1616 := ["aurora_shoulder_left.png", "aurora_shoulder_right.png",
	"aurora_helmet.png", "aurora_shoe_left.png", "aurora_shoe_right.png",
	"aurora_backpack.png"]
const IKON_512 := ["icon_baju.png", "icon_helmet.png", "icon_shoe.png",
	"icon_glove.png", "icon_backpack.png"]
const IKON_SLOT := {
	"body": "icon_baju.png", "head": "icon_helmet.png", "leg": "icon_shoe.png",
	"hand": "icon_glove.png", "backpack": "icon_backpack.png",
}

var lulus: bool = true
var mp_mode: bool = false
var _player: Node2D = null
var _ui: Control = null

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

func _item(id: String, nama: String, ikon: Texture2D) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": "",
		"scene_path": "", "kuantiti": 1}

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)

func _cari_slot(grid: GridContainer, id: String):
	for anak in grid.get_children():
		var data = anak.get("data")
		if typeof(data) == TYPE_DICTIONARY and str(data.get("id", "")) == id:
			return anak
	return null

func _tekstur_aktif(visual: Node) -> Array:
	var hasil: Array = []
	for anak in visual.get_children():
		if anak is Sprite2D and anak.visible and (anak as Sprite2D).texture != null \
				and not str(anak.name).begins_with("AuroraGlove"):
			hasil.append((anak as Sprite2D).texture.resource_path)
	hasil.sort()
	return hasil

func _path_aset(nama: String) -> String:
	return DIR_ASET + nama

func _bil_topeng(spr: Sprite2D) -> int:
	if spr == null:
		return 0
	var bahan := spr.material as ShaderMaterial
	if bahan == null:
		return 0
	return int(bahan.get_shader_parameter("bilangan_topeng"))

func _senarai_topeng(spr: Sprite2D) -> Array:
	var hasil: Array = []
	if spr == null:
		return hasil
	var bahan := spr.material as ShaderMaterial
	if bahan == null:
		return hasil
	var n: int = int(bahan.get_shader_parameter("bilangan_topeng"))
	for i in range(n):
		var tex = bahan.get_shader_parameter("topeng%d" % i)
		if tex is Texture2D:
			hasil.append((tex as Texture2D).resource_path)
	hasil.sort()
	return hasil

func _jalan() -> void:
	await _tunggu(60)

	# Set ujian (set baharu didaftar sebagai data; tiada logik pemain diubah).
	var tex_mock := load("res://assets/aurora/aurora_backpack.png") as Texture2D
	var tex_mock2 := load("res://assets/aurora/aurora_helmet.png") as Texture2D
	DefRef.daftar("item_9001", {
		"slot": "head", "pemetaan": DefRef.PEMETAAN_AURORA,
		"keadaan": DefRef.keadaan_sama([DefRef.lapisan_badan(tex_mock)]),
		"aksi": {},
	})
	DefRef.daftar("item_9002", {
		"slot": "body", "pemetaan": DefRef.PEMETAAN_AURORA,
		"keadaan": DefRef.keadaan_sama([DefRef.lapisan_badan(tex_mock2)]),
		"aksi": {},
	})
	var tex_state: Array = [
		load("res://assets/aurora/aurora_backpack.png") as Texture2D,
		load("res://assets/aurora/aurora_helmet.png") as Texture2D,
		load("res://assets/aurora/aurora_shoulder_left.png") as Texture2D,
		load("res://assets/aurora/aurora_shoe_left.png") as Texture2D,
		load("res://assets/aurora/aurora_shoe_right.png") as Texture2D,
	]
	DefRef.daftar("item_9004", {
		"slot": "head", "pemetaan": DefRef.PEMETAAN_AURORA,
		"keadaan": {
			"idle": [DefRef.lapisan_badan(tex_state[0])],
			"jalan": [DefRef.lapisan_badan(tex_state[1])],
			"terapung": [DefRef.lapisan_badan(tex_state[2])],
			"lombong": [DefRef.lapisan_badan(tex_state[3])],
			"harvest": [DefRef.lapisan_badan(tex_state[4])],
		},
		"aksi": {},
	})

	# --- 1) Aset dan data item ---
	var aset_ok := true
	for nama in PART_1616:
		var tex := load(_path_aset(nama)) as Texture2D
		if tex == null or tex.get_size() != Vector2(1616, 1584):
			aset_ok = false
			print("  aset salah: ", nama, " -> ", tex)
	var glove := load(_path_aset("aurora_glove.png")) as Texture2D
	if glove == null or glove.get_size() != Vector2(68, 174):
		aset_ok = false
	var ikon_ok := true
	for nama in IKON_512:
		var t := load(_path_aset(nama)) as Texture2D
		if t == null or t.get_size() != Vector2(512, 512):
			ikon_ok = false
			print("  ikon salah: ", nama)
	_semak(aset_ok, "A1: 6 bahagian 1616x1584 dan sarung tangan 68x174 wujud")
	_semak(ikon_ok, "A2: 5 ikon UI 512x512 wujud dalam assets/aurora")
	_semak(EquipAuroraRef.SLOTS == ["body", "head", "leg", "hand", "backpack"],
		"A3: 5 slot Aurora (Body/Head/Leg/Hand/Backpack)")
	var data_ok := true
	for slot in EquipAuroraRef.SLOTS:
		var data: Dictionary = EquipAuroraRef.data_item(str(slot))
		var ikon: Texture2D = data.get("ikon")
		if str(data.get("id", "")) == "" or ikon == null \
				or ikon.resource_path != _path_aset(str(IKON_SLOT[slot])) \
				or EquipAuroraRef.slot_untuk_id(str(data.get("id", ""))) != str(slot):
			data_ok = false
	_semak(data_ok, "A4: data item Aurora dan ikon UI ikut slot")

	# --- 2) Pemain dan visual (SP/MP sama) ---
	_player = ASTRO_SCENE.instantiate() as Node2D
	_player.name = "PemainUjianAurora"
	_player.set_meta("local", true)
	add_child(_player)
	await _tunggu(120)
	var sm: Node = _player.get_node_or_null("StateMachine")
	var spr_base := _player.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := _player.get_node_or_null("SpriteAngkasa") as Sprite2D
	var lombong := _player.get_node_or_null("SpriteLombong") as Sprite2D
	var alat := _player.get_node_or_null("SpriteAlat") as Sprite2D
	_semak(sm != null and spr_base != null and spr_angkasa != null
		and lombong != null and alat != null,
		"A5: komponen pemain (state, sprite, alat) wujud")
	if sm == null or spr_base == null or spr_angkasa == null or lombong == null or alat == null:
		_selesai()
		return
	_semak(EquipAuroraRef.mask_aktif(_player) == 0, "A6: bermula tanpa bahagian Aurora")

	EquipAuroraRef.set_slot(_player, "head", true)
	await _tunggu(60)
	var visual: Node2D = _player.get_node_or_null("AuroraVisual") as Node2D
	_semak(visual != null, "A7: AuroraVisual dipasang pada pemain")
	if visual == null:
		_selesai()
		return
	var rapat := visual.position.is_equal_approx(spr_base.position) \
		and absf(visual.rotation - spr_base.rotation) <= 0.001 \
		and visual.scale.is_equal_approx(spr_base.scale)
	_semak(rapat, "A8: lapisan ikut transform SpriteBase")
	var teks := _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_helmet.png")],
		"A9: helmet sahaja -> hanya lapisan helmet (dapat %s)" % str(teks))
	# Topeng kawasan penuh setiap slot Aurora: wujud, saiz kanvas, meliputi
	# kawasan asal di luar bentuk lapisan (contoh rim helmet asal).
	var topeng_kunci := {"body": "badan", "head": "kepala", "leg": "kaki", "backpack": "belakang"}
	var topeng_ok := true
	for slot in ["body", "head", "leg", "backpack"]:
		var spec: Dictionary = DefRef.definisi(DefRef.ID_AURORA_SLOT[slot])
		var lapisan: Array = (spec.get("keadaan", {}) as Dictionary).get("idle", [])
		if lapisan.is_empty():
			topeng_ok = false
			continue
		for lap in lapisan:
			var daftar = (lap as Dictionary).get("topeng", [])
			if typeof(daftar) != TYPE_ARRAY or (daftar as Array).is_empty():
				topeng_ok = false
				continue
			for t in daftar:
				if not (t is Texture2D) or (t as Texture2D).get_size() != Vector2(1616, 1584):
					topeng_ok = false
		var tm := load(_path_aset("topeng_%s.png" % str(topeng_kunci[slot]))) as Texture2D
		if tm == null:
			topeng_ok = false
	_semak(topeng_ok, "A28: setiap item badan Aurora ada topeng kawasan penuh 1616x1584")
	var topeng_titik := {
		"head": [Vector2i(752, 296), ["aurora_helmet.png"]],
		"body": [Vector2i(212, 580), ["aurora_shoulder_left.png", "aurora_shoulder_right.png"]],
		"leg": [Vector2i(424, 188), ["aurora_shoe_left.png", "aurora_shoe_right.png"]],
		"backpack": [Vector2i(156, 956), ["aurora_backpack.png"]],
	}
	var topeng_luar_ok := true
	for slot in topeng_titik.keys():
		var tm := load(_path_aset("topeng_%s.png" % str(topeng_kunci[slot]))) as Texture2D
		var im_t: Image = tm.get_image() if tm != null else null
		if im_t == null:
			topeng_luar_ok = false
			continue
		var titik: Vector2i = topeng_titik[slot][0]
		if im_t.get_pixelv(titik).a <= 0.2:
			topeng_luar_ok = false
		for nama_lap in topeng_titik[slot][1]:
			var lt := load(_path_aset(str(nama_lap))) as Texture2D
			var im_l: Image = lt.get_image() if lt != null else null
			if im_l == null or im_l.get_pixelv(titik).a > 0.05:
				topeng_luar_ok = false
	_semak(topeng_luar_ok, "A29: topeng setiap slot meliputi kawasan asal di luar bentuk lapisan Aurora")
	_semak(lombong.get_node_or_null("AuroraGloveLombong") != null
		and alat.get_node_or_null("AuroraGloveHarvest") != null,
		"A10: node sarung tangan pada animasi lombong dan harvest wujud")

	# Satu per satu: tukar hanya satu bahagian.
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(40)
	_semak(_tekstur_aktif(visual).is_empty(), "A11: mask 0 -> tiada lapisan Aurora")

	EquipAuroraRef.set_slot(_player, "body", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")],
		"A12: baju sahaja -> hanya bahu kiri/kanan (dapat %s)" % str(teks))

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "leg", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")],
		"A13: kasut sahaja -> hanya kasut kiri/kanan (dapat %s)" % str(teks))

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "backpack", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_backpack.png")],
		"A14: backpack sahaja -> hanya backpack (dapat %s)" % str(teks))

	# Glove sahaja: tiada lapisan badan, sarung tangan aktif pada alat.
	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "hand", true)
	await _tunggu(60)
	_semak(_tekstur_aktif(visual).is_empty(), "A15: glove sahaja -> tiada lapisan badan")
	var g_lombong := lombong.get_node_or_null("AuroraGloveLombong") as Sprite2D
	var g_harvest := alat.get_node_or_null("AuroraGloveHarvest") as Sprite2D
	_semak(g_lombong != null and g_lombong.visible and g_harvest != null and g_harvest.visible,
		"A16: glove kelihatan pada animasi lombong dan harvest")
	_semak(g_lombong != null and g_lombong.texture.resource_path == _path_aset("aurora_glove.png")
		and g_harvest != null and g_harvest.texture.resource_path == _path_aset("aurora_glove.png"),
		"A17: glove guna aurora_glove.png")
	if g_lombong != null:
		var jangka := Vector2(118.5 - 80.0 - 35.0 * 0.25, 64.5 - 96.0 - 138.5 * 0.25)
		_semak(g_lombong.position.distance_to(jangka) <= 0.01,
			"A18: kedudukan glove pada tangan lombong (%s)" % str(g_lombong.position))

	# Semua 5 dipakai: 6 lapisan badan + glove, mask 31.
	EquipAuroraRef.set_mask(_player, 31)
	await _tunggu(60)
	teks = _tekstur_aktif(visual)
	_semak(teks.size() == 6 and g_lombong.visible and g_harvest.visible,
		"A19: semua 5 dipakai -> 6 lapisan badan + glove")

	# Tukar ke AngkasaState: lapisan ikut SpriteAngkasa.
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_semak(not spr_angkasa.visible and not spr_base.visible and visual.visible
		and visual.position.is_equal_approx(spr_angkasa.position)
		and absf(visual.rotation - spr_angkasa.rotation) <= 0.001
		and visual.scale.is_equal_approx(spr_angkasa.scale),
		"A20: lapisan ikut SpriteAngkasa dan sprite asal tersorok (tiada ghost)")
	var lapisan_pertama: Sprite2D = null
	for anak in visual.get_children():
		if anak is Sprite2D and anak.visible and not str(anak.name).begins_with("AuroraGlove"):
			lapisan_pertama = anak as Sprite2D
			break
	_semak(lapisan_pertama != null and absf(lapisan_pertama.rotation) <= 0.001,
		"A21: lapisan angkasa tidak diputar 180 darjah")
	var sheet_lombong_alat: Texture2D = load("res://assets/astronout/mining/td_sheet_atas_alat.png")
	var sheet_alat_angkasa: Texture2D = load("res://assets/astronout/harvest/pickaxe_swing_space_alat.png")
	var sheet_alat_base: Texture2D = load("res://assets/astronout/harvest/pickaxe_swing_base_alat.png")
	# Mining: Aurora kekal, hanya gerudi (tanpa badan asal) dan tiada harvest.
	_player.set_meta("lombong_aktif", true)
	await _tunggu(140)
	_semak(lombong.visible and lombong.texture == sheet_lombong_alat
			and not alat.visible and visual.visible and not spr_angkasa.visible,
		"A22: mining Aurora guna gerudi sahaja + badan Aurora, tiada harvest")
	_player.remove_meta("lombong_aktif")
	await _tunggu(140)
	_semak(not lombong.visible and visual.visible and not spr_angkasa.visible,
		"A23: selepas mining Aurora kekal tanpa sprite asal")
	# Harvest Angkasa: pickaxe space tanpa badan asal + badan Aurora.
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_angkasa
			and not lombong.visible and visual.visible and not spr_angkasa.visible,
		"A24: harvest Angkasa Aurora guna pickaxe space + badan Aurora")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(140)
	_semak(not spr_base.visible and visual.visible,
		"A25: BaseState Aurora sembunyi SpriteBase (tiada ghost)")
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_base
			and not lombong.visible and visual.visible and not spr_base.visible,
		"A26: harvest Base Aurora guna pickaxe base + badan Aurora")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)

	# --- 3) UI Equipment ---
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(80)
	_semak(spr_base.visible and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty(),
		"A27: tanggalkan Aurora pulihkan SpriteBase asal")

	# --- 2b) Data-driven: campuran dua set, set baharu dan setiap keadaan ---
	DefRef.daftar("item_9003", {
		"slot": "head", "pemetaan": DefRef.PEMETAAN_AURORA,
		"keadaan": {
			"idle": [DefRef.lapisan_badan(load("res://assets/aurora/aurora_backpack.png") as Texture2D)],
			"jalan": [DefRef.lapisan_badan(load("res://assets/aurora/aurora_helmet.png") as Texture2D)],
			"terapung": [DefRef.lapisan_badan(load("res://assets/aurora/aurora_shoulder_left.png") as Texture2D)],
			"lombong": [DefRef.lapisan_badan(load("res://assets/aurora/aurora_shoe_left.png") as Texture2D)],
			"harvest": [DefRef.lapisan_badan(load("res://assets/aurora/aurora_shoe_right.png") as Texture2D)],
		},
		"aksi": {},
	})
	EquipAuroraRef.set_item(_player, "head", "item_9001")
	await _tunggu(60)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png")]
			and _senarai_topeng(spr_base) == [_path_aset("aurora_backpack.png")]
			and _bil_topeng(spr_base) == 1 and spr_base.visible,
		"B1: set baharu satu bahagian (head) papar lapisan set itu sahaja, topeng ikut bentuk lapisan")
	EquipAuroraRef.set_item(_player, "body", "item_0038")
	await _tunggu(60)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")]
		and spr_base.visible and EquipAuroraRef.mask_aktif(_player) == 1
		and EquipAuroraRef.item_slot(_player, "head") == "item_9001"
		and EquipAuroraRef.item_slot(_player, "body") == "item_0038",
		"B2: campuran dua set (Aurora body + set baharu head) papar kedua-dua lapisan")
	EquipAuroraRef.set_mask(_player, 1)
	await _tunggu(60)
	_semak(EquipAuroraRef.item_slot(_player, "head") == "item_9001"
		and EquipAuroraRef.mask_aktif(_player) == 1
		and _tekstur_aktif(visual) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")],
		"B2b: set_mask Aurora tidak buang item set lain dalam slot berbeza")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(60)
	_semak(_tekstur_aktif(visual).is_empty() and spr_base.visible,
		"B3: tiada equipment -> sprite astronaut asal sahaja")

	EquipAuroraRef.set_item(_player, "head", "item_9003")
	await _tunggu(60)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png")],
		"B4: keadaan idle guna tekstur idle spesifikasi")
	_player.global_position += Vector2(2.0, 0.0)
	await _tunggu(30)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_helmet.png")],
		"B5: keadaan jalan guna tekstur jalan spesifikasi")
	await _tunggu(320)
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(80)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoulder_left.png")],
		"B6: keadaan terapung guna tekstur terapung spesifikasi")
	_player.set_meta("lombong_aktif", true)
	await _tunggu(100)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoe_left.png")],
		"B7: keadaan lombong guna tekstur lombong spesifikasi")
	_player.remove_meta("lombong_aktif")
	_player.set_meta("harvest_aktif", true)
	await _tunggu(100)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoe_right.png")],
		"B8: keadaan harvest guna tekstur harvest spesifikasi")
	_player.remove_meta("harvest_aktif")
	await _tunggu(80)
	EquipAuroraRef.set_mask(_player, 0)
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(120)

	# --- 2c) Tanggal equipment semasa lombong dan harvest ---
	var sh_lombong := load("res://assets/astronout/mining/td_sheet_atas.png") as Texture2D
	var sh_lombong_alat := sheet_lombong_alat
	var sh_harvest_base := load("res://assets/astronout/harvest/pickaxe_swing_base.png") as Texture2D
	var sh_harvest_base_alat := sheet_alat_base
	EquipAuroraRef.set_mask(_player, 31)
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(80)
	_player.set_meta("lombong_aktif", true)
	await _tunggu(120)
	_semak(lombong.visible and lombong.texture == sh_lombong_alat and _tekstur_aktif(visual).size() == 6,
		"C1: Aurora penuh semasa lombong guna helai alat + 6 lapisan")
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(120)
	_semak(lombong.visible and lombong.texture == sh_lombong and _tekstur_aktif(visual).is_empty(),
		"C2: tanggal equipment semasa lombong kembali ke helai astronaut asal")
	_player.remove_meta("lombong_aktif")
	await _tunggu(120)
	_semak(not lombong.visible and spr_angkasa.visible,
		"C3: selepas lombong berhenti sprite asal dipulihkan")

	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(80)
	EquipAuroraRef.set_mask(_player, 31)
	await _tunggu(60)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(120)
	_semak(alat.visible and alat.texture == sh_harvest_base_alat and _tekstur_aktif(visual).size() == 6,
		"C4: Aurora penuh semasa harvest Base guna helai alat + 6 lapisan")
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(120)
	_semak(alat.visible and alat.texture == sh_harvest_base and _tekstur_aktif(visual).is_empty(),
		"C5: tanggal equipment semasa harvest kembali ke helai astronaut asal")
	_player.remove_meta("harvest_aktif")
	await _tunggu(120)
	_semak(not alat.visible and spr_base.visible,
		"C6: selepas harvest berhenti sprite asal dipulihkan")

	# --- 2e) Tanpa Backpack / separa / campuran: sprite asal dipotong ikut bahagian ---
	var shld: Array = [_path_aset("aurora_shoulder_left.png"),
		_path_aset("aurora_shoulder_right.png")]
	shld.sort()
	var topeng_badan: Array = [_path_aset("topeng_badan.png")]
	var topeng_kepala: Array = [_path_aset("topeng_kepala.png")]
	var topeng_kaki: Array = [_path_aset("topeng_kaki.png")]
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(80)
	EquipAuroraRef.set_item(_player, "body", "item_0038")
	await _tunggu(80)
	_semak(spr_base.visible and _tekstur_aktif(visual) == shld
			and _senarai_topeng(spr_base) == topeng_badan and _bil_topeng(spr_base) == 1,
		"E1: Body tanpa Backpack -> topeng kawasan badan penuh (tiada ghost)")
	EquipAuroraRef.set_item(_player, "head", "item_0039")
	EquipAuroraRef.set_item(_player, "leg", "item_0040")
	await _tunggu(80)
	var bahu_dll: Array = shld + [_path_aset("aurora_helmet.png"),
		_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")]
	bahu_dll.sort()
	var topeng_tiga: Array = topeng_badan + topeng_kepala + topeng_kaki
	topeng_tiga.sort()
	_semak(spr_base.visible and _tekstur_aktif(visual) == bahu_dll
			and _senarai_topeng(spr_base) == topeng_tiga and _bil_topeng(spr_base) == 3
			and not topeng_tiga.has(_path_aset("topeng_belakang.png")),
		"E2: Body+Head+Leg tanpa Backpack -> 3 topeng kawasan, tiada topeng backpack")
	EquipAuroraRef.set_item(_player, "backpack", "item_0042")
	await _tunggu(80)
	_semak(not spr_base.visible and _bil_topeng(spr_base) == 0
			and _tekstur_aktif(visual).size() == 6,
		"E3: semua dipakai -> sprite asal tersembunyi penuh")
	EquipAuroraRef.set_item(_player, "backpack", "")
	await _tunggu(80)
	_semak(spr_base.visible and _bil_topeng(spr_base) == 3
			and _senarai_topeng(spr_base) == topeng_tiga,
		"E4: tanggal Backpack sahaja -> sprite asal bertopeng 3 kawasan semula")
	EquipAuroraRef.set_slot_items(_player, {"head": "item_0039"})
	await _tunggu(80)
	_semak(spr_base.visible and _bil_topeng(spr_base) == 1
			and _senarai_topeng(spr_base) == topeng_kepala,
		"E5: Head sahaja -> hanya topeng kawasan kepala, bahagian asal lain kekal")
	EquipAuroraRef.set_slot_items(_player, {"leg": "item_0040"})
	await _tunggu(80)
	_semak(spr_base.visible and _bil_topeng(spr_base) == 1
			and _senarai_topeng(spr_base) == topeng_kaki,
		"E6: Leg sahaja -> hanya topeng kawasan kaki")
	EquipAuroraRef.set_slot_items(_player, {"hand": "item_0041"})
	await _tunggu(80)
	_semak(spr_base.visible and spr_base.material == null and _bil_topeng(spr_base) == 0
			and _tekstur_aktif(visual).is_empty(),
		"E7: Hand sahaja -> sprite asal penuh tanpa topeng, tiada lapisan badan")

	# Jalan (Base) dan terapung (Angkasa) tanpa Backpack.
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(80)
	_player.global_position += Vector2(3.0, 0.0)
	await _tunggu(120)
	_semak(spr_base.visible and _bil_topeng(spr_base) == 1
			and _senarai_topeng(spr_base) == topeng_badan,
		"E8: Base jalan Body tanpa Backpack -> topeng badan kekal")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_semak(spr_angkasa.visible and _bil_topeng(spr_angkasa) == 1
			and _senarai_topeng(spr_angkasa) == topeng_badan and not spr_base.visible,
		"E9: Angkasa terapung Body tanpa Backpack -> SpriteAngkasa bertopeng badan")

	# Lombong tanpa Backpack: helai alat tanpa badan asal, tiada ghost.
	_player.set_meta("lombong_aktif", true)
	await _tunggu(140)
	_semak(lombong.visible and lombong.texture == sheet_lombong_alat
			and spr_angkasa.visible and not spr_base.visible
			and _bil_topeng(spr_angkasa) == 1 and _senarai_topeng(spr_angkasa) == topeng_badan
			and _tekstur_aktif(visual) == shld,
		"E10: lombong Body tanpa Backpack -> badan asal bertopeng + helai alat + 2 lapisan")
	_player.remove_meta("lombong_aktif")
	await _tunggu(140)
	_semak(not lombong.visible and spr_angkasa.visible and not spr_base.visible
			and _bil_topeng(spr_angkasa) == 1 and _senarai_topeng(spr_angkasa) == topeng_badan,
		"E11: selepas lombong sprite asal bertopeng semula")

	# Harvest Base dan Angkasa tanpa Backpack.
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(120)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_base
			and spr_base.visible and not spr_angkasa.visible
			and _bil_topeng(spr_base) == 1 and _senarai_topeng(spr_base) == topeng_badan
			and _tekstur_aktif(visual) == shld,
		"E12: harvest Base Body tanpa Backpack -> badan asal bertopeng + helai alat + 2 lapisan")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)
	_semak(not alat.visible and spr_base.visible and _bil_topeng(spr_base) == 1,
		"E13: selepas harvest Base sprite asal bertopeng semula")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_angkasa
			and spr_angkasa.visible and not spr_base.visible
			and _bil_topeng(spr_angkasa) == 1 and _senarai_topeng(spr_angkasa) == topeng_badan
			and _tekstur_aktif(visual) == shld,
		"E14: harvest Angkasa Body tanpa Backpack -> badan asal bertopeng + helai alat angkasa")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)

	# Campuran dua set: topeng ikut kawasan setiap set yang dipakai.
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(120)
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038", "head": "item_9001"})
	await _tunggu(80)
	var campur: Array = shld + [_path_aset("aurora_backpack.png")]
	campur.sort()
	var topeng_campur: Array = topeng_badan + [_path_aset("aurora_backpack.png")]
	topeng_campur.sort()
	_semak(spr_base.visible and _bil_topeng(spr_base) == 2
			and _senarai_topeng(spr_base) == topeng_campur and _tekstur_aktif(visual) == campur,
		"E15: campuran set -> topeng badan + topeng lapisan set lain")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(80)
	_semak(spr_base.visible and spr_base.material == null and _bil_topeng(spr_base) == 0
			and _tekstur_aktif(visual).is_empty(),
		"E16: semua ditanggalkan -> sprite asal penuh tanpa topeng")

	# --- 2d) Pemain jauh MP: peta equipment ikut snapshot MultiplayerWorld ---
	var se_aktif_asal: bool = NetworkManager.aktif
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	_player.set_meta("local", true)
	var ibu_jauh := Node2D.new()
	add_child(ibu_jauh)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu_jauh.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorldUji"
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	ibu_jauh.add_child(mw)
	await _tunggu(40)
	var data_jauh := {
		"7": {
			"x": 130.0, "y": 120.0, "state": "base", "rot": 0.0, "rot_visual": 0.0,
			"nama": "Rakan", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}, "suit": false, "aurora": 0,
			"peralatan": {"body": "item_0038", "head": "item_9001"},
		},
	}
	mw.call("_on_world_update", data_jauh)
	await _tunggu(100)
	var nod_jauh = mw.get("_pemain_jauh").get("7") as Node2D
	var vis_jauh = nod_jauh.get_node_or_null("AuroraVisual") if nod_jauh != null else null
	_semak(nod_jauh != null and vis_jauh != null
		and _tekstur_aktif(vis_jauh) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")]
		and (nod_jauh.get_node("SpriteBase") as Sprite2D).visible,
		"D1: pemain jauh MP papar campuran set ikut snapshot peralatan")
	var data_jauh2 := data_jauh.duplicate(true)
	data_jauh2["7"]["peralatan"] = {"head": "item_0039"}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(nod_jauh != null and nod_jauh.is_inside_tree()
		and _tekstur_aktif(vis_jauh) == [_path_aset("aurora_helmet.png")],
		"D2: kemas kini snapshot tukar equipment pemain jauh")
	data_jauh2["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(nod_jauh != null and _tekstur_aktif(vis_jauh).is_empty(),
		"D3: equipment pemain jauh ditanggalkan ikut snapshot")
	data_jauh2["7"]["peralatan"] = {"body": "item_0038"}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	var jauh_base := nod_jauh.get_node("SpriteBase") as Sprite2D
	var jauh_alat := nod_jauh.get_node("SpriteAlat") as Sprite2D
	var jauh_shld: Array = [_path_aset("aurora_shoulder_left.png"),
		_path_aset("aurora_shoulder_right.png")]
	jauh_shld.sort()
	var jauh_topeng: Array = [_path_aset("topeng_badan.png")]
	_semak(nod_jauh != null and jauh_base.visible and _bil_topeng(jauh_base) == 1
			and _senarai_topeng(jauh_base) == jauh_topeng
			and _tekstur_aktif(vis_jauh) == jauh_shld,
		"D4: pemain jauh MP Body tanpa Backpack -> SpriteBase bertopeng kawasan badan")
	nod_jauh.set_meta("harvest_jauh_aktif", true)
	nod_jauh.set_meta("harvest_jauh_sampai", Time.get_ticks_msec() / 1000.0 + 5.0)
	await _tunggu(140)
	_semak(jauh_alat.visible and jauh_alat.texture == sheet_alat_base
			and jauh_base.visible and _bil_topeng(jauh_base) == 1
			and _senarai_topeng(jauh_base) == jauh_topeng
			and _tekstur_aktif(vis_jauh) == jauh_shld,
		"D5: harvest pemain jauh MP tanpa Backpack -> badan asal bertopeng + helai alat")
	nod_jauh.set_meta("harvest_jauh_aktif", false)
	await _tunggu(140)
	_semak(not jauh_alat.visible and jauh_base.visible and _bil_topeng(jauh_base) == 1
			and _senarai_topeng(jauh_base) == jauh_topeng,
		"D6: selepas harvest pemain jauh sprite asal bertopeng semula")
	data_jauh2["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(jauh_base.visible and jauh_base.material == null and _bil_topeng(jauh_base) == 0,
		"D7: equipment pemain jauh ditanggalkan -> sprite asal penuh tanpa topeng")
	ibu_jauh.queue_free()
	await _tunggu(60)
	NetworkManager.aktif = se_aktif_asal
	NetworkManager.mod_server = false
	var senarai: Array = [_item("item_0009", "Steel", IKON_STEEL)]
	for slot in EquipAuroraRef.SLOTS:
		senarai.append(EquipAuroraRef.data_item(str(slot)))
	_set_inv(senarai)
	var layar := Control.new()
	layar.name = "LayarUjiAurora"
	layar.size = Vector2(280.0, 480.0)
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	_ui.z_index = 10
	layar.add_child(_ui)
	await _tunggu(60)
	_ui.call("show_inventory")
	await _tunggu(120)
	var panel: Control = _ui.get("_panel") as Control
	_semak(panel != null, "U1: panel Player Inventory terbuka")
	if panel == null:
		_selesai()
		return
	var grid := panel.get("grid_beg") as GridContainer
	var butang_use := panel.get("butang_use") as Button
	_semak(grid != null and butang_use != null, "U2: grid dan butang Use wujud")
	if grid == null or butang_use == null:
		_selesai()
		return
	var slot_helmet = _cari_slot(grid, "item_0039")
	_semak(slot_helmet != null, "U3: Aurora Helmet ada dalam grid inventori")
	if slot_helmet == null:
		_selesai()
		return

	# Double-tap Helmet dalam grid = pasang.
	panel.call("_lepas_seret_slot", slot_helmet, Vector2.ZERO, false)
	await _tunggu(30)
	panel.call("_lepas_seret_slot", slot_helmet, Vector2.ZERO, false)
	await _tunggu(120)
	_semak(EquipAuroraRef.slot_aktif(_player, "head"), "U4: double-tap memasang Aurora Helmet")
	_semak(EquipAuroraRef.mask_aktif(_player) == 2,
		"U5: hanya Head dipasang (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(_cari_slot(grid, "item_0039") == null, "U6: Helmet disembunyikan dari grid")
	_semak(_cari_slot(grid, "item_0038") != null and _cari_slot(grid, "item_0042") != null,
		"U7: item Aurora lain kekal dalam grid")
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_helmet.png")],
		"U8: hanya helmet bertukar pada pemain")
	_semak(butang_use.text == "Unequip" and not butang_use.disabled,
		"U9: butang Use jadi Unequip (teks %s)" % butang_use.text)

	# Tekan Unequip -> Helmet kembali ke grid.
	butang_use.pressed.emit()
	await _tunggu(120)
	_semak(not EquipAuroraRef.slot_aktif(_player, "head")
		and EquipAuroraRef.mask_aktif(_player) == 0,
		"U10: tekan Unequip menanggalkan Helmet")
	_semak(_cari_slot(grid, "item_0039") != null, "U11: Helmet kembali ke grid")
	_semak(butang_use.text == "Equip" and not butang_use.disabled,
		"U12: butang kembali Equip (teks %s)" % butang_use.text)
	_semak(_tekstur_aktif(visual).is_empty(), "U13: visual kembali asal")

	# Paparan Equipment: 5 slot, ikon ikut slot.
	_ui.call("buka_paparan", "pemain_equipment")
	await _tunggu(160)
	panel = _ui.get("_panel") as Control
	butang_use = panel.get("butang_use") as Button if panel != null else null
	var slot_ganti: Dictionary = panel.get("_slot_ganti") if panel != null else {}
	_semak(panel != null and slot_ganti.has("body") and slot_ganti.has("head")
		and slot_ganti.has("leg") and slot_ganti.has("hand") and slot_ganti.has("backpack"),
		"U14: UI Equipment ada 5 slot termasuk Backpack")
	for slot_id in EquipAuroraRef.SLOTS:
		var data: Dictionary = EquipAuroraRef.data_item(str(slot_id))
		panel.call("_pasang_aurora", data)
		await _tunggu(50)
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 31, "U15: semua 5 bahagian boleh dipasang dari UI Equipment")
	var slot_ok := true
	for slot_id in EquipAuroraRef.SLOTS:
		var s = slot_ganti.get(str(slot_id), {}).get("slot")
		var d: Dictionary = s.get("data") if is_instance_valid(s) else {}
		var ikon: Texture2D = d.get("ikon")
		if str(d.get("id", "")) != EquipAuroraRef.id_untuk_slot(str(slot_id)) \
				or ikon == null or ikon.resource_path != _path_aset(str(IKON_SLOT[slot_id])):
			slot_ok = false
	_semak(slot_ok, "U16: setiap slot Equipment memapar item dan ikonnya")
	_semak(_tekstur_aktif(visual).size() == 6
		and g_lombong.visible and g_harvest.visible,
		"U17: semua bahagian kelihatan pada pemain")

	# Tap slot Head -> keterangan Helmet, butang Unequip -> tanggal Head sahaja.
	var slot_head = slot_ganti.get("head", {}).get("slot")
	var data_head: Dictionary = panel.call("_data_slot_ganti", "head")
	panel.call("_papar_keterangan", data_head, false)
	await _tunggu(60)
	_semak(butang_use.text == "Unequip" and not butang_use.disabled,
		"U18: tap slot Head -> butang Unequip")
	butang_use.pressed.emit()
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 29,
		"U19: Unequip slot Head menanggalkan Head sahaja (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(_tekstur_aktif(visual).size() == 5, "U20: lapisan lain kekal")
	_semak(is_instance_valid(slot_head) and (slot_head.get("data") as Dictionary).is_empty(),
		"U21: slot Head kosong semula")

	# Double-tap slot Leg -> tanggal Leg sahaja.
	var slot_leg = slot_ganti.get("leg", {}).get("slot")
	panel.call("_lepas_seret_slot", slot_leg, Vector2.ZERO, false)
	await _tunggu(30)
	panel.call("_lepas_seret_slot", slot_leg, Vector2.ZERO, false)
	await _tunggu(120)
	_semak(EquipAuroraRef.mask_aktif(_player) == 25,
		"U22: double-tap slot Leg menanggalkan Leg sahaja (mask %d)" % EquipAuroraRef.mask_aktif(_player))
	_semak(g_lombong.visible and g_harvest.visible, "U23: glove kekal selepas Leg ditanggalkan")

	# Semua ditanggalkan -> rupa asal.
	for slot_id in EquipAuroraRef.SLOTS:
		var s = slot_ganti.get(str(slot_id), {}).get("slot")
		var d: Dictionary = s.get("data") if is_instance_valid(s) else {}
		if not d.is_empty():
			panel.call("_tanggal_aurora", d)
			await _tunggu(50)
	await _tunggu(100)
	_semak(EquipAuroraRef.mask_aktif(_player) == 0, "U24: semua ditanggalkan -> mask 0")
	_semak(_tekstur_aktif(visual).is_empty() and not g_lombong.visible and not g_harvest.visible,
		"U25: rupa astronaut kembali asal sepenuhnya")

	# --- 4) Semakan setiap item satu per satu (idle/jalan/terapung/lombong/harvest/tanggal) ---
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(80)
	var semasa_f = sm.get("state_sekarang")
	if semasa_f == null or str(semasa_f.name) != "BaseState":
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(120)
	var kasut: Array = [_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")]
	kasut.sort()
	var sheet_lombong_asal := load("res://assets/astronout/mining/td_sheet_atas.png") as Texture2D
	var sheet_alat_angkasa_asal := load("res://assets/astronout/harvest/pickaxe_swing_space.png") as Texture2D
	var kes_item: Array = [
		{"slot": "body", "id": "item_0038", "teks": shld,
			"topeng": _path_aset("topeng_badan.png"), "ganti": true},
		{"slot": "head", "id": "item_0039", "teks": [_path_aset("aurora_helmet.png")],
			"topeng": _path_aset("topeng_kepala.png"), "ganti": true},
		{"slot": "leg", "id": "item_0040", "teks": kasut,
			"topeng": _path_aset("topeng_kaki.png"), "ganti": true},
		{"slot": "backpack", "id": "item_0042", "teks": [_path_aset("aurora_backpack.png")],
			"topeng": _path_aset("topeng_belakang.png"), "ganti": true},
		{"slot": "hand", "id": "item_0041", "teks": [], "topeng": "", "ganti": false},
	]
	for k in kes_item:
		var slot_k: String = str(k["slot"])
		var teks_k: Array = k["teks"]
		var ganti_k: bool = bool(k["ganti"])
		var topeng_jangka: Array = [] if str(k["topeng"]) == "" else [str(k["topeng"])]
		EquipAuroraRef.set_slot_items(_player, {slot_k: str(k["id"])})
		await _tunggu(90)
		_semak(_tekstur_aktif(visual) == teks_k and spr_base.visible
				and _bil_topeng(spr_base) == topeng_jangka.size()
				and _senarai_topeng(spr_base) == topeng_jangka,
			"F1[%s]: idle Base ikut item sahaja tanpa ghost" % slot_k)
		_player.global_position += Vector2(3.0, 0.0)
		await _tunggu(100)
		_semak(_tekstur_aktif(visual) == teks_k and spr_base.visible and not spr_angkasa.visible
				and _bil_topeng(spr_base) == topeng_jangka.size()
				and _senarai_topeng(spr_base) == topeng_jangka,
			"F2[%s]: jalan Base kekal topeng item" % slot_k)
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await _tunggu(130)
		_semak(_tekstur_aktif(visual) == teks_k and spr_angkasa.visible and not spr_base.visible
				and _bil_topeng(spr_angkasa) == topeng_jangka.size()
				and _senarai_topeng(spr_angkasa) == topeng_jangka,
			"F3[%s]: terapung Angkasa ikut topeng item" % slot_k)
		_player.set_meta("lombong_aktif", true)
		await _tunggu(140)
		if ganti_k:
			_semak(lombong.visible and lombong.texture == sheet_lombong_alat
					and spr_angkasa.visible and not spr_base.visible
					and _bil_topeng(spr_angkasa) == topeng_jangka.size()
					and _senarai_topeng(spr_angkasa) == topeng_jangka
					and _tekstur_aktif(visual) == teks_k,
				"F4[%s]: lombong guna helai alat + badan asal bertopeng" % slot_k)
		else:
			_semak(lombong.visible and lombong.texture == sheet_lombong_asal
					and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty(),
				"F4[%s]: lombong item tangan kekal helai asal" % slot_k)
		_player.remove_meta("lombong_aktif")
		await _tunggu(120)
		_player.set_meta("harvest_aktif", true)
		await _tunggu(140)
		if ganti_k:
			_semak(alat.visible and alat.texture == sheet_alat_angkasa
					and spr_angkasa.visible and not spr_base.visible
					and _bil_topeng(spr_angkasa) == topeng_jangka.size()
					and _senarai_topeng(spr_angkasa) == topeng_jangka
					and _tekstur_aktif(visual) == teks_k,
				"F5[%s]: harvest Angkasa guna helai alat angkasa + topeng item" % slot_k)
		else:
			_semak(alat.visible and alat.texture == sheet_alat_angkasa_asal
					and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty(),
				"F5[%s]: harvest Angkasa item tangan kekal helai asal" % slot_k)
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(140)
		if ganti_k:
			_semak(alat.visible and alat.texture == sheet_alat_base
					and spr_base.visible and not spr_angkasa.visible
					and _bil_topeng(spr_base) == topeng_jangka.size()
					and _senarai_topeng(spr_base) == topeng_jangka
					and _tekstur_aktif(visual) == teks_k,
				"F6[%s]: harvest Base guna helai alat base + topeng item" % slot_k)
		else:
			_semak(alat.visible and alat.texture == sh_harvest_base
					and not spr_base.visible and _tekstur_aktif(visual).is_empty(),
				"F6[%s]: harvest Base item tangan kekal helai asal" % slot_k)
		_player.remove_meta("harvest_aktif")
		await _tunggu(140)
		_semak(not alat.visible and not lombong.visible and spr_base.visible
				and not spr_angkasa.visible and _bil_topeng(spr_base) == topeng_jangka.size()
				and _senarai_topeng(spr_base) == topeng_jangka
				and _tekstur_aktif(visual) == teks_k,
			"F7[%s]: selepas aksi rupa item kekal betul" % slot_k)
		EquipAuroraRef.set_slot_items(_player, {})
		await _tunggu(100)
		_semak(spr_base.visible and spr_base.material == null and _bil_topeng(spr_base) == 0
				and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty()
				and not g_lombong.visible and not g_harvest.visible,
			"F8[%s]: tanggal item pulihkan rupa asal" % slot_k)
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(70)
	EquipAuroraRef.set_item(_player, "body", "item_tidak_wujud")
	await _tunggu(50)
	_semak(EquipAuroraRef.item_slot(_player, "body") == "item_0038",
		"F9: id bukan Aurora yang tidak dikenali tidak menukar equipment")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(60)
	_selesai()

func _selesai() -> void:
	_set_inv([])
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
