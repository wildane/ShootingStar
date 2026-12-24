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

func _lapisan_tekstur(visual: Node, nama_fail: String) -> Sprite2D:
	for anak in visual.get_children():
		if anak is Sprite2D and (anak as Sprite2D).texture != null \
				and (anak as Sprite2D).texture.resource_path.get_file() == nama_fail:
			return anak as Sprite2D
	return null

func _kasut_aktif(visual: Node) -> Array:
	var hasil: Array = []
	for anak in visual.get_children():
		if anak is Sprite2D and (anak as Sprite2D).visible and (anak as Sprite2D).texture != null:
			var nama: String = (anak as Sprite2D).texture.resource_path.get_file()
			if nama == "aurora_shoe_left.png" or nama == "aurora_shoe_right.png":
				hasil.append(nama)
	hasil.sort()
	return hasil

func _api_jet(visual: Node) -> Sprite2D:
	return visual.get_node_or_null("ApiJetpack/Api") as Sprite2D

func _path_aset(nama: String) -> String:
	return DIR_ASET + nama

const PART_SLOT := {
	"kepala": "head", "badan": "body", "kaki": "leg", "belakang": "backpack",
}

func _asal_root(visual: Node) -> Node2D:
	return visual.get_node_or_null("BahagianAsal") as Node2D

func _asal_spr(visual: Node, part: String) -> Sprite2D:
	var root := _asal_root(visual)
	if root == null:
		return null
	return root.get_node_or_null("Asal_%s" % part) as Sprite2D

func _asal_aktif(visual: Node) -> Array:
	var hasil: Array = []
	var root := _asal_root(visual)
	if root == null or not root.visible:
		return hasil
	for anak in root.get_children():
		if anak is Sprite2D and (anak as Sprite2D).visible \
				and (anak as Sprite2D).texture != null \
				and str(anak.name).begins_with("Asal_"):
			hasil.append(str(anak.name).substr(5))
	hasil.sort()
	return hasil

func _tekstur_asal(visual: Node, part: String) -> String:
	var sp := _asal_spr(visual, part)
	if sp == null or not sp.visible or sp.texture == null:
		return ""
	return sp.texture.resource_path

func _keluarga_dari_tex(tex: Texture2D) -> String:
	if tex == null:
		return ""
	match tex.resource_path.get_file():
		"astro_idle_base.png":
			return "idle"
		"astro_walk_base.png":
			return "jalan"
		"astro_float_idle.png":
			return "terapung_idle"
		"astro_float_move.png":
			return "terapung_move"
	return ""

func _keluarga_base(pemain: Node, spr: Sprite2D) -> String:
	var fam := _keluarga_dari_tex(spr.texture if spr != null else null)
	if fam != "":
		return fam
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa != null and str(semasa.name).to_lower().contains("angkasa"):
			return "terapung_idle"
	var walk := pemain.get_node_or_null("SpriteBase")
	if walk != null and bool(walk.get("_jalan_aktif")):
		return "jalan"
	return "idle"

func _path_asal(family: String, part: String) -> String:
	return "res://assets/astronout/bahagian/asal_%s_%s.png" % [family, part]

func _jangka_asal(family: String, diliputi: Array) -> Array:
	var hasil: Array = []
	var fam: Dictionary = DefRef.BAHAGIAN_ASAL.get(family, {})
	var parts: Dictionary = fam.get("parts", {})
	for part in ["badan", "kaki", "belakang", "kepala"]:
		if diliputi.has(str(PART_SLOT[part])):
			continue
		var v: Vector4 = parts.get(part, Vector4.ZERO)
		if v.z > 0.0 and v.w > 0.0:
			hasil.append(part)
	hasil.sort()
	return hasil

func _semak_asal(visual: Node, family: String, diliputi: Array, label: String) -> void:
	var jangka := _jangka_asal(family, diliputi)
	var aktif := _asal_aktif(visual)
	var ok: bool = aktif == jangka
	if ok:
		for p in jangka:
			if _tekstur_asal(visual, str(p)) != _path_asal(family, str(p)):
				ok = false
			var sp := _asal_spr(visual, str(p))
			if sp != null:
				var g: Dictionary = DefRef.geometri_bahagian(family, str(p))
				if sp.hframes != int(g.get("n", 1)):
					ok = false
	_semak(ok, "%s (aktif %s/%s, jangka %s/%s)" % [
		label, str(aktif), family, str(jangka), family])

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
	# Ujian ini menguji mod frame-swap lama; cut-out ada ujian sendiri.
	_player.set_meta("gaya_cutout", false)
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
	# Bahagian asal: setiap keluarga ada jalur tekstur setiap bahagian yang
	# bersih (saiz ikut geometri) dan tiada lagi shader/topeng lama.
	var asal_aset_ok := true
	var fail_bahagian := ""
	for fam in DefRef.BAHAGIAN_ASAL.keys():
		var fam_d: Dictionary = DefRef.BAHAGIAN_ASAL[fam]
		var n_f: int = int(fam_d.get("n", 1))
		var parts_d: Dictionary = fam_d.get("parts", {})
		for part in parts_d.keys():
			var v: Vector4 = parts_d[part]
			var jalur: String = _path_asal(str(fam), str(part))
			if v.z > 0.0 and v.w > 0.0:
				var tex_p := load(jalur) as Texture2D
				if tex_p == null or tex_p.get_size() != Vector2(v.z * n_f, v.w):
					asal_aset_ok = false
					fail_bahagian = jalur
			elif ResourceLoader.exists(jalur):
				asal_aset_ok = false
				fail_bahagian = "kosong " + jalur
	_semak(asal_aset_ok, "A28: jalur bahagian asal wujud dengan saiz geometri betul (%s)" % fail_bahagian)
	_semak(not ResourceLoader.exists("res://scene/astro/topeng_sumber.gdshader")
		and not ResourceLoader.exists("res://assets/aurora/topeng_badan.png")
		and not ResourceLoader.exists("res://assets/aurora/topeng_kepala.png")
		and not ResourceLoader.exists("res://assets/aurora/topeng_kaki.png")
		and not ResourceLoader.exists("res://assets/aurora/topeng_belakang.png"),
		"A29: shader dan tekstur topeng lama sudah dibuang")
	# Semakan piksel: setiap titik idle hanya dalam satu bahagian asal.
	var idle_parts: Dictionary = {}
	for part in ["kepala", "badan", "kaki", "belakang"]:
		var t_p := load(_path_asal("idle", str(part))) as Texture2D
		idle_parts[part] = t_p.get_image() if t_p != null else null
	var titik_bahagian := {
		"kepala": Vector2i(200, 171), "badan": Vector2i(50, 140),
		"kaki": Vector2i(110, 255), "belakang": Vector2i(128, 20),
	}
	var piksel_ok := true
	for part in titik_bahagian.keys():
		var g: Dictionary = DefRef.geometri_bahagian("idle", str(part))
		var titik: Vector2i = titik_bahagian[part]
		var lx: int = titik.x - int(g.get("x0", 0))
		var ly: int = titik.y - int(g.get("y0", 0))
		for q in titik_bahagian.keys():
			var im_q: Image = idle_parts.get(q)
			var ada: bool = false
			if im_q != null:
				var gq: Dictionary = DefRef.geometri_bahagian("idle", str(q))
				var qx: int = titik.x - int(gq.get("x0", 0))
				var qy: int = titik.y - int(gq.get("y0", 0))
				if qx >= 0 and qy >= 0 and qx < im_q.get_width() and qy < im_q.get_height():
					ada = im_q.get_pixel(qx, qy).a > 0.05
			if (str(q) == str(part)) != ada:
				piksel_ok = false
			if str(q) == str(part) and (lx < 0 or ly < 0):
				piksel_ok = false
	_semak(piksel_ok, "A29b: piksel idle tiada bertindih atau tertinggal antara bahagian")
	# Helmet sahaja: sprite asal penuh tersembunyi, 3 bahagian asal lain kekal.
	_semak(not spr_base.visible
		and _asal_aktif(visual) == ["badan", "belakang", "kaki"]
		and _tekstur_asal(visual, "badan") == _path_asal("idle", "badan")
		and _tekstur_asal(visual, "kaki") == _path_asal("idle", "kaki")
		and _tekstur_asal(visual, "belakang") == _path_asal("idle", "belakang"),
		"A29c: helmet sahaja -> SpriteBase tersorok, bahagian asal lain kelihatan")
	_semak(lombong.get_node_or_null("AuroraGloveLombong") != null
		and alat.get_node_or_null("AuroraGloveHarvest") != null,
		"A10: node sarung tangan pada animasi lombong dan harvest wujud")

	# Satu per satu: tukar hanya satu bahagian.
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(40)
	_semak(_tekstur_aktif(visual).is_empty() and _asal_aktif(visual).is_empty() and spr_base.visible,
		"A11: mask 0 -> tiada lapisan Aurora, sprite asal penuh")

	EquipAuroraRef.set_slot(_player, "body", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")],
		"A12: baju sahaja -> hanya bahu kiri/kanan (dapat %s)" % str(teks))
	_semak_asal(visual, _keluarga_base(_player, spr_base), ["body"],
		"A12b: baju sahaja -> bahagian asal lain ikut sprite")
	_semak(not spr_base.visible, "A12c: baju sahaja -> SpriteBase penuh tersorok")

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "leg", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")],
		"A13: kasut sahaja -> hanya kasut kiri/kanan (dapat %s)" % str(teks))
	_semak_asal(visual, _keluarga_base(_player, spr_base), ["leg"],
		"A13b: kasut sahaja -> bahagian asal lain ikut sprite")

	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "backpack", true)
	await _tunggu(40)
	teks = _tekstur_aktif(visual)
	_semak(teks == [_path_aset("aurora_backpack.png")],
		"A14: backpack sahaja -> hanya backpack (dapat %s)" % str(teks))
	_semak_asal(visual, _keluarga_base(_player, spr_base), ["backpack"],
		"A14b: backpack sahaja -> bahagian asal lain ikut sprite")

	# Glove sahaja: tiada lapisan badan, sarung tangan aktif pada alat.
	EquipAuroraRef.set_mask(_player, 0)
	EquipAuroraRef.set_slot(_player, "hand", true)
	await _tunggu(60)
	_semak(_tekstur_aktif(visual).is_empty() and _asal_aktif(visual).is_empty()
		and spr_base.visible, "A15: glove sahaja -> tiada lapisan badan, sprite asal penuh")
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
	_semak(teks.size() == 6 and g_lombong.visible and g_harvest.visible
		and _asal_aktif(visual).is_empty() and not spr_base.visible,
		"A19: semua 5 dipakai -> 6 lapisan badan + glove, tiada bahagian asal")

	# Tukar ke AngkasaState: lapisan ikut SpriteAngkasa.
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_semak(not spr_angkasa.visible and not spr_base.visible and visual.visible
		and visual.position.is_equal_approx(spr_angkasa.position)
		and absf(visual.rotation - spr_angkasa.rotation) <= 0.001
		and visual.scale.is_equal_approx(spr_angkasa.scale),
		"A20: lapisan ikut SpriteAngkasa dan sprite asal tersorok (tiada ghost)")
	_semak(_asal_aktif(visual).is_empty(), "A20b: semua bahagian Aurora -> tiada bahagian asal")
	var lapisan_pertama: Sprite2D = null
	for anak in visual.get_children():
		if anak is Sprite2D and anak.visible and not str(anak.name).begins_with("AuroraGlove"):
			lapisan_pertama = anak as Sprite2D
			break
	_semak(lapisan_pertama != null and absf(lapisan_pertama.rotation) < 0.2,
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
	_semak(spr_base.visible and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty()
		and _asal_aktif(visual).is_empty(),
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
	var fam_b1 := _keluarga_base(_player, spr_base)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png")]
			and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal(fam_b1, ["head"])
			and _tekstur_asal(visual, "kepala") == ""
			and _tekstur_asal(visual, "badan") == _path_asal(fam_b1, "badan")
			and _tekstur_asal(visual, "kaki") == _path_asal(fam_b1, "kaki")
			and _tekstur_asal(visual, "belakang") == _path_asal(fam_b1, "belakang"),
		"B1: set baharu satu bahagian (head) papar lapisan set itu, bahagian asal lain kekal")
	EquipAuroraRef.set_item(_player, "body", "item_0038")
	await _tunggu(60)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")]
		and not spr_base.visible and EquipAuroraRef.mask_aktif(_player) == 1
		and EquipAuroraRef.item_slot(_player, "head") == "item_9001"
		and EquipAuroraRef.item_slot(_player, "body") == "item_0038"
		and _asal_aktif(visual) == _jangka_asal(fam_b1, ["body", "head"]),
		"B2: campuran dua set (Aurora body + set baharu head) papar kedua-dua lapisan, kaki+belakang asal kekal")
	EquipAuroraRef.set_mask(_player, 1)
	await _tunggu(60)
	_semak(EquipAuroraRef.item_slot(_player, "head") == "item_9001"
		and EquipAuroraRef.mask_aktif(_player) == 1
		and _tekstur_aktif(visual) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")],
		"B2b: set_mask Aurora tidak buang item set lain dalam slot berbeza")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(60)
	_semak(_tekstur_aktif(visual).is_empty() and spr_base.visible and _asal_aktif(visual).is_empty(),
		"B3: tiada equipment -> sprite astronaut asal sahaja")

	EquipAuroraRef.set_item(_player, "head", "item_9003")
	await _tunggu(60)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_backpack.png")]
		and _asal_aktif(visual) == _jangka_asal("idle", ["head"]),
		"B4: keadaan idle guna tekstur idle spesifikasi + bahagian asal idle")
	_player.global_position += Vector2(2.0, 0.0)
	await _tunggu(30)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_helmet.png")]
		and not spr_base.visible
		and _asal_aktif(visual) == _jangka_asal("jalan", ["head"])
		and _tekstur_asal(visual, "badan") == _path_asal("jalan", "badan"),
		"B5: keadaan jalan guna tekstur jalan spesifikasi + bahagian asal jalan")
	await _tunggu(320)
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(80)
	var fam_b6 := _keluarga_dari_tex(spr_angkasa.texture)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoulder_left.png")]
		and not spr_angkasa.visible
		and _asal_aktif(visual) == _jangka_asal(fam_b6, ["head"])
		and _tekstur_asal(visual, "badan") == _path_asal(fam_b6, "badan"),
		"B6: keadaan terapung guna tekstur terapung spesifikasi + bahagian asal terapung (%s)" % fam_b6)
	_player.set_meta("lombong_aktif", true)
	await _tunggu(100)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoe_left.png")]
		and lombong.visible and lombong.texture == sheet_lombong_alat
		and _asal_aktif(visual) == _jangka_asal("lombong", ["head"]),
		"B7: keadaan lombong guna tekstur lombong spesifikasi + bahagian asal lombong")
	_player.remove_meta("lombong_aktif")
	_player.set_meta("harvest_aktif", true)
	await _tunggu(100)
	_semak(_tekstur_aktif(visual) == [_path_aset("aurora_shoe_right.png")]
		and alat.visible and alat.texture == sheet_alat_angkasa
		and _asal_aktif(visual) == _jangka_asal("harvest_angkasa", ["head"]),
		"B8: keadaan harvest guna tekstur harvest spesifikasi + bahagian asal harvest")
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
	_semak(lombong.visible and lombong.texture == sh_lombong_alat and _tekstur_aktif(visual).size() == 6
		and not spr_angkasa.visible and _asal_aktif(visual).is_empty(),
		"C1: Aurora penuh semasa lombong guna helai alat + 6 lapisan, tiada bahagian asal")
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(120)
	_semak(lombong.visible and lombong.texture == sh_lombong and _tekstur_aktif(visual).is_empty()
		and _asal_aktif(visual).is_empty(),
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
	_semak(alat.visible and alat.texture == sh_harvest_base_alat and _tekstur_aktif(visual).size() == 6
		and not spr_base.visible and _asal_aktif(visual).is_empty(),
		"C4: Aurora penuh semasa harvest Base guna helai alat + 6 lapisan, tiada bahagian asal")
	EquipAuroraRef.set_mask(_player, 0)
	await _tunggu(120)
	_semak(alat.visible and alat.texture == sh_harvest_base and _tekstur_aktif(visual).is_empty()
		and _asal_aktif(visual).is_empty(),
		"C5: tanggal equipment semasa harvest kembali ke helai astronaut asal")
	_player.remove_meta("harvest_aktif")
	await _tunggu(120)
	_semak(not alat.visible and spr_base.visible,
		"C6: selepas harvest berhenti sprite asal dipulihkan")

	# --- 2e) Tanpa Backpack / separa / campuran: bahagian asal dipotong ikut slot ---
	var shld: Array = [_path_aset("aurora_shoulder_left.png"),
		_path_aset("aurora_shoulder_right.png")]
	shld.sort()
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(80)
	EquipAuroraRef.set_item(_player, "body", "item_0038")
	await _tunggu(80)
	var fam_e1 := _keluarga_base(_player, spr_base)
	_semak(not spr_base.visible and _tekstur_aktif(visual) == shld,
		"E1: Body tanpa Backpack -> SpriteBase tersorok, hanya shoulder Aurora")
	_semak_asal(visual, fam_e1, ["body"],
		"E1b: Body sahaja -> kepala/kaki/belakang asal (%s)" % fam_e1)
	EquipAuroraRef.set_item(_player, "head", "item_0039")
	EquipAuroraRef.set_item(_player, "leg", "item_0040")
	await _tunggu(80)
	var bahu_dll: Array = shld + [_path_aset("aurora_helmet.png"),
		_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")]
	bahu_dll.sort()
	_semak(not spr_base.visible and _tekstur_aktif(visual) == bahu_dll,
		"E2: Body+Head+Leg tanpa Backpack -> 5 lapisan Aurora, SpriteBase tersorok")
	_semak_asal(visual, fam_e1, ["body", "head", "leg"],
		"E2b: Body+Head+Leg -> hanya backpack asal kelihatan")
	EquipAuroraRef.set_item(_player, "backpack", "item_0042")
	await _tunggu(80)
	_semak(not spr_base.visible and _asal_aktif(visual).is_empty()
			and _tekstur_aktif(visual).size() == 6,
		"E3: semua dipakai -> sprite asal tersembunyi penuh, tiada bahagian asal")
	EquipAuroraRef.set_item(_player, "backpack", "")
	await _tunggu(80)
	_semak(not spr_base.visible and _asal_aktif(visual) == _jangka_asal(fam_e1, ["body", "head", "leg"])
			and _tekstur_aktif(visual) == bahu_dll,
		"E4: tanggal Backpack sahaja -> bahagian backpack asal kembali, 5 lapisan kekal")
	EquipAuroraRef.set_slot_items(_player, {"head": "item_0039"})
	await _tunggu(80)
	_semak(not spr_base.visible and _asal_aktif(visual) == _jangka_asal(fam_e1, ["head"])
			and _tekstur_aktif(visual) == [_path_aset("aurora_helmet.png")],
		"E5: Head sahaja -> hanya kepala Aurora diganti, bahagian asal lain kekal")
	EquipAuroraRef.set_slot_items(_player, {"leg": "item_0040"})
	await _tunggu(80)
	var kasut_e: Array = [_path_aset("aurora_shoe_left.png"), _path_aset("aurora_shoe_right.png")]
	kasut_e.sort()
	_semak(not spr_base.visible and _asal_aktif(visual) == _jangka_asal(fam_e1, ["leg"])
			and _tekstur_aktif(visual) == kasut_e,
		"E6: Leg sahaja -> hanya kasut Aurora diganti, bahagian asal lain kekal")
	EquipAuroraRef.set_slot_items(_player, {"hand": "item_0041"})
	await _tunggu(80)
	_semak(spr_base.visible and spr_base.material == null and _asal_aktif(visual).is_empty()
			and _tekstur_aktif(visual).is_empty(),
		"E7: Hand sahaja -> sprite asal penuh, tiada lapisan badan")

	# Jalan (Base) dan terapung (Angkasa) body sahaja.
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(80)
	_player.global_position += Vector2(3.0, 0.0)
	await _tunggu(120)
	_semak(not spr_base.visible and not spr_angkasa.visible
			and _asal_aktif(visual) == _jangka_asal("jalan", ["body"])
			and _tekstur_asal(visual, "kepala") == _path_asal("jalan", "kepala")
			and _tekstur_aktif(visual) == shld,
		"E8: Base jalan Body tanpa Backpack -> bahagian asal jalan, SpriteBase tersorok")
	_semak(_asal_root(visual) != null and _asal_root(visual).position.is_equal_approx(Vector2.ZERO)
			and absf(_asal_root(visual).rotation) <= 0.001
			and _asal_root(visual).scale.is_equal_approx(Vector2.ONE),
		"E8b: BahagianAsal sejajar dengan visual")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	var fam_e9 := _keluarga_dari_tex(spr_angkasa.texture)
	_semak(not spr_angkasa.visible and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal(fam_e9, ["body"])
			and _tekstur_asal(visual, "kepala") == _path_asal(fam_e9, "kepala")
			and _tekstur_aktif(visual) == shld,
		"E9: Angkasa terapung Body tanpa Backpack -> bahagian asal terapung (%s)" % fam_e9)

	# Lombong tanpa Backpack: helai alat tanpa badan asal + bahagian asal lombong.
	_player.set_meta("lombong_aktif", true)
	await _tunggu(140)
	_semak(lombong.visible and lombong.texture == sheet_lombong_alat
			and not spr_angkasa.visible and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal("lombong", ["body"])
			and _tekstur_aktif(visual) == shld,
		"E10: lombong Body tanpa Backpack -> helai alat + bahagian asal lombong + 2 lapisan")
	_semak(_asal_root(visual) != null
			and _asal_root(visual).global_transform.is_equal_approx(lombong.global_transform),
		"E10b: BahagianAsal lombong sejajar dengan SpriteLombong")
	_player.remove_meta("lombong_aktif")
	await _tunggu(140)
	var fam_e11 := _keluarga_dari_tex(spr_angkasa.texture)
	_semak(not lombong.visible and not spr_angkasa.visible and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal(fam_e11, ["body"]),
		"E11: selepas lombong bahagian asal terapung kembali")

	# Harvest Base dan Angkasa tanpa Backpack.
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(120)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_base
			and not spr_base.visible and not spr_angkasa.visible
			and _asal_aktif(visual) == _jangka_asal("harvest_base", ["body"])
			and _tekstur_aktif(visual) == shld,
		"E12: harvest Base Body tanpa Backpack -> helai alat base + bahagian asal harvest base")
	_semak(_asal_root(visual) != null
			and _asal_root(visual).global_transform.is_equal_approx(alat.global_transform),
		"E12b: BahagianAsal harvest sejajar dengan SpriteAlat")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)
	var fam_e13 := _keluarga_base(_player, spr_base)
	_semak(not alat.visible and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal(fam_e13, ["body"]),
		"E13: selepas harvest Base bahagian asal base kembali (%s)" % fam_e13)
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(120)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(140)
	_semak(alat.visible and alat.texture == sheet_alat_angkasa
			and not spr_angkasa.visible and not spr_base.visible
			and _asal_aktif(visual) == _jangka_asal("harvest_angkasa", ["body"])
			and _tekstur_aktif(visual) == shld,
		"E14: harvest Angkasa Body tanpa Backpack -> helai alat angkasa + bahagian asal harvest angkasa")
	_player.remove_meta("harvest_aktif")
	await _tunggu(140)

	# Campuran dua set: bahagian asal ikut slot.
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(120)
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038", "head": "item_9001"})
	await _tunggu(80)
	var fam_e15 := _keluarga_base(_player, spr_base)
	var campur: Array = shld + [_path_aset("aurora_backpack.png")]
	campur.sort()
	_semak(not spr_base.visible and _asal_aktif(visual) == _jangka_asal(fam_e15, ["body", "head"])
			and _tekstur_aktif(visual) == campur,
		"E15: campuran set -> bahagian kaki+belakang asal, lapisan Aurora ikut set")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(80)
	_semak(spr_base.visible and spr_base.material == null and _asal_aktif(visual).is_empty()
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
	if nod_jauh != null:
		# Bahagian D menguji mod frame-swap pada pemain jauh MP.
		nod_jauh.set_meta("gaya_cutout", false)
		await _tunggu(80)
	var vis_jauh = nod_jauh.get_node_or_null("AuroraVisual") if nod_jauh != null else null
	var jauh_base = nod_jauh.get_node("SpriteBase") as Sprite2D if nod_jauh != null else null
	var jauh_alat = nod_jauh.get_node("SpriteAlat") as Sprite2D if nod_jauh != null else null
	var fam_jauh1 := _keluarga_base(nod_jauh, jauh_base) if nod_jauh != null else "idle"
	_semak(nod_jauh != null and vis_jauh != null
		and _tekstur_aktif(vis_jauh) == [_path_aset("aurora_backpack.png"),
			_path_aset("aurora_shoulder_left.png"), _path_aset("aurora_shoulder_right.png")]
		and not jauh_base.visible
		and _asal_aktif(vis_jauh) == _jangka_asal(fam_jauh1, ["body", "head"]),
		"D1: pemain jauh MP papar campuran set ikut snapshot peralatan, bahagian asal lain kekal")
	var data_jauh2 := data_jauh.duplicate(true)
	data_jauh2["7"]["peralatan"] = {"head": "item_0039"}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(nod_jauh != null and nod_jauh.is_inside_tree()
		and _tekstur_aktif(vis_jauh) == [_path_aset("aurora_helmet.png")]
		and not jauh_base.visible
		and _asal_aktif(vis_jauh) == _jangka_asal(_keluarga_base(nod_jauh, jauh_base), ["head"]),
		"D2: kemas kini snapshot tukar equipment pemain jauh")
	data_jauh2["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(nod_jauh != null and _tekstur_aktif(vis_jauh).is_empty()
		and jauh_base.visible and _asal_aktif(vis_jauh).is_empty(),
		"D3: equipment pemain jauh ditanggalkan ikut snapshot")
	data_jauh2["7"]["peralatan"] = {"body": "item_0038"}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	var jauh_shld: Array = [_path_aset("aurora_shoulder_left.png"),
		_path_aset("aurora_shoulder_right.png")]
	jauh_shld.sort()
	var fam_jauh4 := _keluarga_base(nod_jauh, jauh_base)
	_semak(nod_jauh != null and not jauh_base.visible and _tekstur_aktif(vis_jauh) == jauh_shld
			and _asal_aktif(vis_jauh) == _jangka_asal(fam_jauh4, ["body"])
			and _tekstur_asal(vis_jauh, "kepala") == _path_asal(fam_jauh4, "kepala"),
		"D4: pemain jauh MP Body tanpa Backpack -> SpriteBase tersorok, bahagian asal lain kekal")
	nod_jauh.set_meta("harvest_jauh_aktif", true)
	nod_jauh.set_meta("harvest_jauh_sampai", Time.get_ticks_msec() / 1000.0 + 5.0)
	await _tunggu(140)
	_semak(jauh_alat.visible and jauh_alat.texture == sheet_alat_base
			and not jauh_base.visible
			and _asal_aktif(vis_jauh) == _jangka_asal("harvest_base", ["body"])
			and _tekstur_aktif(vis_jauh) == jauh_shld,
		"D5: harvest pemain jauh MP tanpa Backpack -> helai alat + bahagian asal harvest base")
	nod_jauh.set_meta("harvest_jauh_aktif", false)
	await _tunggu(140)
	var fam_jauh6 := _keluarga_base(nod_jauh, jauh_base)
	_semak(not jauh_alat.visible and not jauh_base.visible
			and _asal_aktif(vis_jauh) == _jangka_asal(fam_jauh6, ["body"]),
		"D6: selepas harvest pemain jauh bahagian asal base kembali")
	data_jauh2["7"]["peralatan"] = {}
	mw.call("_on_world_update", data_jauh2)
	await _tunggu(80)
	_semak(jauh_base.visible and jauh_base.material == null and _asal_aktif(vis_jauh).is_empty(),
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
		{"slot": "body", "id": "item_0038", "teks": shld, "ganti": true},
		{"slot": "head", "id": "item_0039", "teks": [_path_aset("aurora_helmet.png")], "ganti": true},
		{"slot": "leg", "id": "item_0040", "teks": kasut, "ganti": true},
		{"slot": "backpack", "id": "item_0042", "teks": [_path_aset("aurora_backpack.png")], "ganti": true},
		{"slot": "hand", "id": "item_0041", "teks": [], "ganti": false},
	]
	for k in kes_item:
		var slot_k: String = str(k["slot"])
		var teks_k: Array = k["teks"]
		var ganti_k: bool = bool(k["ganti"])
		var dil_k: Array = [slot_k] if ganti_k else []
		EquipAuroraRef.set_slot_items(_player, {slot_k: str(k["id"])})
		await _tunggu(90)
		var fam_f1 := _keluarga_base(_player, spr_base)
		if ganti_k:
			var j1: Array = _jangka_asal(fam_f1, dil_k)
			var p1: String = str(j1[0]) if not j1.is_empty() else ""
			_semak(_tekstur_aktif(visual) == teks_k and not spr_base.visible
					and _asal_aktif(visual) == j1
					and (p1 == "" or _tekstur_asal(visual, p1) == _path_asal(fam_f1, p1)),
				"F1[%s]: idle Base ikut item, bahagian asal lain kekal (%s)" % [slot_k, fam_f1])
		else:
			_semak(_tekstur_aktif(visual) == teks_k and spr_base.visible
					and _asal_aktif(visual).is_empty(),
				"F1[%s]: idle Base item tangan -> sprite asal penuh" % slot_k)
		_player.global_position += Vector2(3.0, 0.0)
		await _tunggu(100)
		if ganti_k:
			var j2: Array = _jangka_asal("jalan", dil_k)
			var p2: String = str(j2[0]) if not j2.is_empty() else ""
			var teks_f2: Array = _tekstur_aktif(visual)
			var ok_f2: bool = teks_f2 == teks_k
			if slot_k == "leg":
				# Kasut Aurora bergilir ikut frame jalan asal (satu kasut setiap frame).
				ok_f2 = teks_f2.size() == 1 and teks_k.has(str(teks_f2[0]))
			_semak(ok_f2 and not spr_base.visible and not spr_angkasa.visible
					and _asal_aktif(visual) == j2
					and (p2 == "" or _tekstur_asal(visual, p2) == _path_asal("jalan", p2)),
				"F2[%s]: jalan Base bahagian asal jalan" % slot_k)
		else:
			_semak(_tekstur_aktif(visual) == teks_k and spr_base.visible and not spr_angkasa.visible
					and _asal_aktif(visual).is_empty(),
				"F2[%s]: jalan Base item tangan kekal sprite asal" % slot_k)
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await _tunggu(130)
		var fam_f3 := _keluarga_dari_tex(spr_angkasa.texture)
		if fam_f3 == "":
			fam_f3 = "terapung_move"
		if ganti_k:
			var j3: Array = _jangka_asal(fam_f3, dil_k)
			var p3: String = str(j3[0]) if not j3.is_empty() else ""
			_semak(_tekstur_aktif(visual) == teks_k and not spr_angkasa.visible and not spr_base.visible
					and _asal_aktif(visual) == j3
					and (p3 == "" or _tekstur_asal(visual, p3) == _path_asal(fam_f3, p3)),
				"F3[%s]: terapung Angkasa bahagian asal terapung (%s)" % [slot_k, fam_f3])
		else:
			_semak(_tekstur_aktif(visual) == teks_k and spr_angkasa.visible and not spr_base.visible
					and _asal_aktif(visual).is_empty(),
				"F3[%s]: terapung Angkasa item tangan kekal sprite asal" % slot_k)
		_player.set_meta("lombong_aktif", true)
		await _tunggu(140)
		if ganti_k:
			_semak(lombong.visible and lombong.texture == sheet_lombong_alat
					and not spr_angkasa.visible and not spr_base.visible
					and _asal_aktif(visual) == _jangka_asal("lombong", dil_k)
					and _tekstur_aktif(visual) == teks_k,
				"F4[%s]: lombong guna helai alat + bahagian asal lombong" % slot_k)
		else:
			_semak(lombong.visible and lombong.texture == sheet_lombong_asal
					and not spr_angkasa.visible and _asal_aktif(visual).is_empty()
					and _tekstur_aktif(visual).is_empty(),
				"F4[%s]: lombong item tangan kekal helai asal" % slot_k)
		_player.remove_meta("lombong_aktif")
		await _tunggu(120)
		_player.set_meta("harvest_aktif", true)
		await _tunggu(140)
		if ganti_k:
			_semak(alat.visible and alat.texture == sheet_alat_angkasa
					and not spr_angkasa.visible and not spr_base.visible
					and _asal_aktif(visual) == _jangka_asal("harvest_angkasa", dil_k)
					and _tekstur_aktif(visual) == teks_k,
				"F5[%s]: harvest Angkasa guna helai alat angkasa + bahagian asal harvest angkasa" % slot_k)
		else:
			_semak(alat.visible and alat.texture == sheet_alat_angkasa_asal
					and not spr_angkasa.visible and _asal_aktif(visual).is_empty()
					and _tekstur_aktif(visual).is_empty(),
				"F5[%s]: harvest Angkasa item tangan kekal helai asal" % slot_k)
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(140)
		if ganti_k:
			_semak(alat.visible and alat.texture == sheet_alat_base
					and not spr_base.visible and not spr_angkasa.visible
					and _asal_aktif(visual) == _jangka_asal("harvest_base", dil_k)
					and _tekstur_aktif(visual) == teks_k,
				"F6[%s]: harvest Base guna helai alat base + bahagian asal harvest base" % slot_k)
		else:
			_semak(alat.visible and alat.texture == sh_harvest_base
					and not spr_base.visible and _asal_aktif(visual).is_empty()
					and _tekstur_aktif(visual).is_empty(),
				"F6[%s]: harvest Base item tangan kekal helai asal" % slot_k)
		_player.remove_meta("harvest_aktif")
		await _tunggu(140)
		var fam_f7 := _keluarga_base(_player, spr_base)
		if ganti_k:
			_semak(not alat.visible and not lombong.visible and not spr_base.visible
					and not spr_angkasa.visible
					and _asal_aktif(visual) == _jangka_asal(fam_f7, dil_k)
					and _tekstur_aktif(visual) == teks_k,
				"F7[%s]: selepas aksi rupa item kekal betul (%s)" % [slot_k, fam_f7])
		else:
			_semak(not alat.visible and not lombong.visible and spr_base.visible
					and not spr_angkasa.visible and _asal_aktif(visual).is_empty()
					and _tekstur_aktif(visual) == teks_k,
				"F7[%s]: selepas aksi item tangan kekal rupa asal" % slot_k)
		EquipAuroraRef.set_slot_items(_player, {})
		await _tunggu(100)
		_semak(spr_base.visible and spr_base.material == null and _asal_aktif(visual).is_empty()
				and not spr_angkasa.visible and _tekstur_aktif(visual).is_empty()
				and not g_lombong.visible and not g_harvest.visible,
			"F8[%s]: tanggal item pulihkan rupa asal" % slot_k)
	# --- 5) Animasi setiap item Aurora satu per satu (idle/jalan/terbang) ---
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(100)
	if str(sm.get("state_sekarang").name) != "BaseState":
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(140)
	_player.set_meta("local", true)

	# G1: Shoe sahaja -> kasut melangkah bergilir ikut frame jalan asal.
	EquipAuroraRef.set_slot_items(_player, {"leg": "item_0040"})
	await _tunggu(120)
	_semak(_kasut_aktif(visual).size() == 2, "G1a: Shoe sahaja idle papar dua kasut Aurora")
	var lihat_kiri := false
	var lihat_kanan := false
	for _i in 90:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		var kasut_g1 := _kasut_aktif(visual)
		if kasut_g1.size() == 1 and str(kasut_g1[0]) == "aurora_shoe_left.png":
			lihat_kiri = true
		elif kasut_g1.size() == 1 and str(kasut_g1[0]) == "aurora_shoe_right.png":
			lihat_kanan = true
	_semak(lihat_kiri and lihat_kanan,
		"G1b: Shoe sahaja jalan -> kasut kiri/kanan bergilir ikut frame")
	await _tunggu(360)
	_semak(_kasut_aktif(visual).size() == 2, "G1c: Shoe sahaja berhenti -> dua kasut kembali")

	# G2: Helmet sahaja -> ikut frame kepala asal (sudut berubah setiap frame).
	EquipAuroraRef.set_slot_items(_player, {"head": "item_0039"})
	await _tunggu(120)
	var sudut_helmet := {}
	var akhir_g2 := Time.get_ticks_msec() + 1700
	while Time.get_ticks_msec() < akhir_g2:
		await get_tree().process_frame
		var lap_h := _lapisan_tekstur(visual, "aurora_helmet.png")
		if lap_h != null and lap_h.visible:
			sudut_helmet[snappedf(rad_to_deg(lap_h.rotation - PI), 0.05)] = true
	_semak(sudut_helmet.size() >= 2 and sudut_helmet.has(0.0),
		"G2: Helmet sahaja idle -> sudut kepala beranimasi ikut 4 frame asal (%s)" % str(sudut_helmet.keys()))

	# G3: Backpack sahaja -> api jetpack main bila terbang (panjang + percikan).
	EquipAuroraRef.set_slot_items(_player, {"backpack": "item_0042"})
	await _tunggu(120)
	var api := _api_jet(visual)
	_semak(api != null and not api.visible, "G3a: Backpack sahaja di Base -> api jetpad tersorok")
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu(160)
	_semak(api != null and api.visible and api.texture == DefRef.T_API_TERAPUNG,
		"G3b: Backpack sahaja terapung idle -> api jet kecil main")
	var frame_api := {}
	for _i in 90:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if api != null and api.visible:
			frame_api[api.frame] = true
	_semak(api != null and api.visible and api.texture == DefRef.T_API_TERBANG
			and frame_api.size() >= 3,
		"G3c: Backpack sahaja terbang -> api panjang + percikan beranimasi (%s)" % str(frame_api.keys()))
	var lap_bp := _lapisan_tekstur(visual, "aurora_backpack.png")
	_semak(lap_bp != null and absf(lap_bp.rotation) <= 0.001,
		"G3d: Backpack terbang -> bahu/backpack diam, api sahaja bergerak")

	# G4: Set penuh terbang -> api main, tiada kaki Aurora, bahu diam.
	EquipAuroraRef.set_mask(_player, 31)
	await _tunggu(120)
	var frame_api4 := {}
	var bahu_beku := true
	var pos_bahu: Vector2 = Vector2.ZERO
	var ada_bahu := false
	var lepas_bahu := false
	for _i in 90:
		_player.global_position += Vector2(0.8, 0.0)
		await get_tree().process_frame
		if api != null and api.visible and api.texture == DefRef.T_API_TERBANG:
			frame_api4[api.frame] = true
		var lap_s := _lapisan_tekstur(visual, "aurora_shoulder_left.png")
		if lap_s != null and lap_s.visible:
			if not ada_bahu:
				ada_bahu = true
				pos_bahu = lap_s.position
				lepas_bahu = true
			elif lepas_bahu and not lap_s.position.is_equal_approx(pos_bahu):
				bahu_beku = false
	var kaki_penuh := _kasut_aktif(visual)
	_semak(api != null and api.visible and api.texture == DefRef.T_API_TERBANG
			and frame_api4.size() >= 3 and kaki_penuh.is_empty() and bahu_beku,
		"G4: set penuh terbang -> api beranimasi, tiada kaki, bahu diam (api %s, kasut %s)" % [
			str(frame_api4.keys()), str(kaki_penuh)])
	_player.velocity = Vector2.ZERO
	await _tunggu(360)
	_semak(_kasut_aktif(visual).size() == 2 and api != null and api.visible
			and api.texture == DefRef.T_API_TERAPUNG,
		"G4b: set penuh terapung idle -> kasut kembali, api kecil main")
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu(140)
	_semak(api != null and not api.visible, "G4c: kembali Base -> api jetpack tersorok")

	# G5: Glove sahaja -> ikut helai alat/hand semasa harvest.
	EquipAuroraRef.set_slot_items(_player, {"hand": "item_0041"})
	await _tunggu(120)
	_player.set_meta("harvest_aktif", true)
	await _tunggu(160)
	var pos_glove := {}
	for _i in 60:
		await get_tree().process_frame
		if g_harvest != null and g_harvest.visible:
			pos_glove[Vector2i(roundi(g_harvest.position.x * 2.0), roundi(g_harvest.position.y * 2.0))] = true
	_semak(pos_glove.size() >= 2, "G5: Glove harvest bergerak ikut frame tangan asal (%d posisi)" % pos_glove.size())
	_player.remove_meta("harvest_aktif")
	await _tunggu(160)

	# G6: Body sahaja -> bahu beranimasi ikut frame badan asal.
	EquipAuroraRef.set_slot_items(_player, {"body": "item_0038"})
	await _tunggu(120)
	var pos_badan := {}
	var akhir_g6 := Time.get_ticks_msec() + 1700
	while Time.get_ticks_msec() < akhir_g6:
		await get_tree().process_frame
		var lap_b := _lapisan_tekstur(visual, "aurora_shoulder_left.png")
		if lap_b != null and lap_b.visible:
			pos_badan[Vector2i(roundi(lap_b.position.x * 100.0), roundi(lap_b.position.y * 100.0))] = true
	_semak(pos_badan.size() >= 2, "G6: Body sahaja idle -> bahu beranimasi ikut frame badan asal")
	EquipAuroraRef.set_slot_items(_player, {})
	await _tunggu(100)
	if str(sm.get("state_sekarang").name) != "BaseState":
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu(140)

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
