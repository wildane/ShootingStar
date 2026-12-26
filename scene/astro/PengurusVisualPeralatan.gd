extends Node2D

## Pengurus visual equipment berdata: membaca item yang dipakai bagi setiap
## slot (body/head/leg/hand/backpack), memilih lapisan tekstur ikut keadaan
## (idle/jalan/terapung/lombong/harvest), menyalin transform sprite sumber, dan
## mengurus tekstur aksi serta sarung tangan. Tiada semakan keras nama set.
## Dikongsi SP/MP; node ini dinamakan "AuroraVisual" untuk keserasian.

const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const SKRIP_CUTOUT := preload("res://scene/astro/VisualCutout.gd")
const SLOT_BADAN_WAJIB: Array = ["body", "head", "leg", "backpack"]
const PART_SLOT: Dictionary = {
	"belakang": "backpack", "badan": "body", "kaki": "leg", "kepala": "head",
}
const URUTAN_ASAL: Array = ["belakang", "badan", "kaki", "kepala"]
const META_SLOT: String = "peralatan_slot"
const META_MASK: String = "aurora_dipasang"
const META_DURA: String = "peralatan_dura"

var _slot_item: Dictionary = {}
var _mask: int = 0
var _lapisan: Array = []
var _sarung: Array = []
var _sumber_disembunyi: Array = []
var _asal_root: Node2D = null
var _asal_spr: Dictionary = {}
var _api_spr: Sprite2D = null
var _cutout: Node2D = null

func _ready() -> void:
	z_index = 1
	# Jalankan selepas sprite/state/MP mengemas kini visibility supaya sprite
	# asal tidak sempat muncul di bawah equipment pada bingkai yang sama.
	process_priority = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sedia_bahagian_asal()
	_sedia_api()
	_sedia_cutout()
	_sedia_sarung_tangan()
	var pemain: Node = get_parent()
	if pemain != null and pemain.has_meta(META_SLOT):
		var items = pemain.get_meta(META_SLOT, {})
		if typeof(items) == TYPE_DICTIONARY:
			_set_slot_items(items, false)
			return
	_bina_lapisan()
	_kemas_kini_lapisan()

func set_mask(mask: int) -> void:
	mask &= 31
	# Kekalkan item set lain; hanya slot Aurora dikemas kini ikut bitmask.
	var items: Dictionary = _slot_item.duplicate()
	for slot in DefRef.ID_AURORA_SLOT.keys():
		var kunci_slot := str(slot)
		var id_aurora := str(DefRef.ID_AURORA_SLOT[slot])
		var bit: int = int(DefRef.BIT_AURORA.get(kunci_slot, 0))
		if bit == 0:
			continue
		if (mask & bit) != 0:
			items[kunci_slot] = id_aurora
		elif str(items.get(kunci_slot, "")) == id_aurora:
			items.erase(kunci_slot)
	_set_slot_items(items, true)

func get_mask() -> int:
	return _mask

func set_slot_items(items: Dictionary) -> void:
	_set_slot_items(items, true)

func get_slot_items() -> Dictionary:
	return _slot_item.duplicate()

func set_item(slot: String, id_item: String) -> void:
	if not DefRef.SLOTS.has(slot):
		return
	var items: Dictionary = _slot_item.duplicate()
	if id_item == "":
		items.erase(slot)
	else:
		var spec: Dictionary = DefRef.definisi(id_item)
		if spec.is_empty() or str(spec.get("slot", "")) != slot:
			return
		items[slot] = id_item
	_set_slot_items(items, true)

func item_slot(slot: String) -> String:
	return str(_slot_item.get(slot, ""))

func slot_aktif(slot: String) -> bool:
	return str(_slot_item.get(slot, "")) != ""

func _set_slot_items(items, update_meta: bool = true) -> void:
	var dura_lama: Dictionary = {}
	var pemain_dura: Node = get_parent()
	if pemain_dura != null:
		var mentah_dura = pemain_dura.get_meta(META_DURA, {})
		if typeof(mentah_dura) == TYPE_DICTIONARY:
			dura_lama = (mentah_dura as Dictionary).duplicate()
	var bersih: Dictionary = {}
	if typeof(items) == TYPE_DICTIONARY:
		for slot in DefRef.SLOTS:
			var id_item: String = str((items as Dictionary).get(slot, ""))
			if id_item == "":
				continue
			var spec: Dictionary = DefRef.definisi(id_item)
			if spec.is_empty() or str(spec.get("slot", "")) != str(slot):
				continue
			bersih[str(slot)] = id_item
	_slot_item = bersih
	_mask = 0
	for slot in _slot_item.keys():
		var bit: int = int(DefRef.bit_aurora(str(_slot_item[slot])))
		if bit != 0:
			_mask |= bit
	# Kekalkan durability item yang sama; item baharu mula 100.
	var dura_baru: Dictionary = {}
	for slot in _slot_item.keys():
		dura_baru[str(slot)] = clampi(int(dura_lama.get(str(slot), 100)), 0, 100)
	var pemain: Node = get_parent()
	if update_meta and pemain != null:
		pemain.set_meta(META_SLOT, _slot_item.duplicate())
		pemain.set_meta(META_MASK, _mask)
		pemain.set_meta(META_DURA, dura_baru)
	_bina_lapisan()
	_kemas_kini_lapisan()

func _bina_lapisan() -> void:
	for lap in _lapisan:
		var lama: Sprite2D = lap.get("sprite")
		if is_instance_valid(lama):
			if lama.get_parent() == self:
				remove_child(lama)
			lama.queue_free()
	_lapisan.clear()
	_sedia_sarung_tangan()
	for slot in _slot_item.keys():
		var id_item: String = str(_slot_item[slot])
		var spec: Dictionary = DefRef.definisi(id_item)
		if spec.is_empty():
			continue
		var keadaan: Dictionary = spec.get("keadaan", {})
		var kunci_map: Dictionary = {}
		for nama_keadaan in DefRef.KEADAAN:
			var senarai = keadaan.get(nama_keadaan, keadaan.get("idle", []))
			if typeof(senarai) != TYPE_ARRAY:
				continue
			for i in range((senarai as Array).size()):
				var layer = senarai[i]
				if typeof(layer) != TYPE_DICTIONARY:
					continue
				if str(layer.get("peranan", "badan")) != "badan":
					continue
				var tex: Texture2D = layer.get("tekstur")
				if tex == null:
					continue
				var offset: Vector2 = layer.get("offset", Vector2.ZERO)
				var ganti: bool = bool(layer.get("ganti_sumber", false))
				var kunci: String = "%s|%s|%d|%s|%s|%s" % [
					str(slot), id_item, i, tex.resource_path, str(ganti), str(offset)]
				if not kunci_map.has(kunci):
					var sp := Sprite2D.new()
					sp.name = "Lapisan_%s_%d" % [str(slot), _lapisan.size()]
					sp.texture = tex
					sp.centered = false
					sp.visible = false
					sp.z_index = 1
					add_child(sp)
					var pemetaan = layer.get("pemetaan", {})
					if typeof(pemetaan) != TYPE_DICTIONARY or (pemetaan as Dictionary).is_empty():
						pemetaan = spec.get("pemetaan", {})
					var entri: Dictionary = {
						"slot": str(slot),
						"item_id": id_item,
						"keadaan": {},
						"sprite": sp,
						"ganti_sumber": ganti,
						"offset": offset,
						"pemetaan": pemetaan,
					}
					kunci_map[kunci] = entri
					_lapisan.append(entri)
				kunci_map[kunci]["keadaan"][str(nama_keadaan)] = true

func _sedia_sarung_tangan() -> void:
	var pemain: Node = get_parent()
	if pemain == null:
		return
	for id_item in DefRef.semua_id():
		var spec: Dictionary = DefRef.definisi(str(id_item))
		var keadaan: Dictionary = spec.get("keadaan", {})
		for nama_keadaan in keadaan.keys():
			var senarai = keadaan[nama_keadaan]
			if typeof(senarai) != TYPE_ARRAY:
				continue
			for layer in senarai:
				if typeof(layer) != TYPE_DICTIONARY:
					continue
				if str(layer.get("peranan", "")) != "tangan":
					continue
				_cipta_sarung_untuk(id_item, spec, layer)

func _cipta_sarung_untuk(id_item: String, spec: Dictionary, layer: Dictionary) -> void:
	for e in _sarung:
		if str(e.get("item_id", "")) == str(id_item) \
				and str(e.get("slot", "")) == str(spec.get("slot", "")) \
				and str(e.get("nama_node", "")) == str(layer.get("nama_node", "")):
			return
	var pemain: Node = get_parent()
	if pemain == null:
		return
	var aksi: String = str(layer.get("aksi", ""))
	var nama_ibu: String = str(layer.get("ibu", ""))
	if nama_ibu == "":
		nama_ibu = "SpriteLombong" if aksi == "lombong" else "SpriteAlat"
	var ibu: Node = pemain.get_node_or_null(nama_ibu)
	if ibu == null:
		return
	var tex: Texture2D = layer.get("tekstur")
	if tex == null:
		return
	var nama_node: String = str(layer.get("nama_node", "Tangan_%s_%s" % [id_item, aksi]))
	var g_lama := ibu.get_node_or_null(nama_node)
	if g_lama != null and is_instance_valid(g_lama):
		return
	var g := Sprite2D.new()
	g.name = nama_node
	g.texture = tex
	g.centered = false
	g.scale = Vector2(float(layer.get("skala", 1.0)), float(layer.get("skala", 1.0)))
	g.visible = false
	g.z_index = 1
	ibu.add_child(g)
	_sarung.append({
		"slot": str(spec.get("slot", "")),
		"item_id": str(id_item),
		"nama_node": nama_node,
		"sprite": g,
		"layer": layer,
	})

func _kemas_kini_lapisan() -> void:
	_kemas_kini_badan()
	_kemas_kini_sarung()

func _process(_delta: float) -> void:
	_kemas_kini_badan()
	_kemas_kini_sarung()

func _keadaan_semasa(pemain: Node) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return "idle"
	if _sedang_lombong(pemain):
		return "lombong"
	if _sedang_harvest(pemain):
		return "harvest"
	if _di_angkasa(pemain):
		return "terapung"
	var walk := pemain.get_node_or_null("SpriteBase")
	if walk != null and bool(walk.get("_jalan_aktif")):
		return "jalan"
	if pemain is CharacterBody2D:
		if (pemain as CharacterBody2D).velocity.length() > 4.0:
			return "jalan"
	return "idle"

func _sedang_lombong(astro: Node) -> bool:
	if astro.is_in_group("DalamKapal") or bool(astro.get_meta("dalam_kapal", false)):
		return false
	if bool(astro.get_meta("local", false)):
		if bool(astro.get_meta("lombong_aktif", false)):
			return true
		if astro.has_meta("batu_lombong_aktif"):
			var batu = astro.get_meta("batu_lombong_aktif")
			if batu != null and is_instance_valid(batu):
				return true
		if astro.has_meta("sentuh_meteorit") and str(astro.get_meta("sentuh_meteorit")) != "":
			return true
		return false
	return bool(astro.get_meta("lombong_jauh_aktif", false))

func _sedang_harvest(astro: Node) -> bool:
	if astro.is_in_group("DalamKapal") or bool(astro.get_meta("dalam_kapal", false)):
		return false
	if bool(astro.get_meta("local", false)):
		if bool(astro.get_meta("harvest_aktif", false)):
			return true
		if astro.has_meta("mayat_harvest_aktif"):
			var mayat = astro.get_meta("mayat_harvest_aktif")
			if mayat != null and is_instance_valid(mayat):
				return true
		return false
	return bool(astro.get_meta("harvest_jauh_aktif", false))

func _di_angkasa(astro: Node) -> bool:
	var sm := astro.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")

func _lapisan_keadaan(spec: Dictionary, keadaan: String) -> Array:
	var semua: Dictionary = spec.get("keadaan", {})
	var senarai = semua.get(keadaan, semua.get("idle", []))
	return senarai if typeof(senarai) == TYPE_ARRAY else []

## Peta slot badan yang diliputi lapisan ganti_sumber aktif pada keadaan ini.
func _slot_diliputi(keadaan: String) -> Dictionary:
	var hasil: Dictionary = {}
	for slot in SLOT_BADAN_WAJIB:
		var id_item: String = str(_slot_item.get(str(slot), ""))
		if id_item == "":
			continue
		var spec: Dictionary = DefRef.definisi(id_item)
		if spec.is_empty():
			continue
		for layer in _lapisan_keadaan(spec, keadaan):
			if typeof(layer) != TYPE_DICTIONARY:
				continue
			if str(layer.get("peranan", "badan")) != "badan":
				continue
			if not bool(layer.get("ganti_sumber", false)):
				continue
			if layer.get("tekstur") == null:
				continue
			hasil[str(slot)] = true
			break
	return hasil

func _liputan_penuh(keadaan: String) -> bool:
	return _slot_diliputi(keadaan).size() >= SLOT_BADAN_WAJIB.size()

## Benar bila semua bahagian badan (body/head/leg/backpack) bertutup penuh.
func badan_lengkap() -> bool:
	return _liputan_penuh(_keadaan_semasa(get_parent()))

## Benar bila ada sekurang-kurangnya satu lapisan badan berganti_sumber aktif.
func _ada_ganti(keadaan: String) -> bool:
	return not _slot_diliputi(keadaan).is_empty()

## Tekstur aksi (drill/harvest) daripada spesifikasi item yang dipakai, atau null.
## Bila ada mana-mana lapisan badan berganti_sumber, helai alat tanpa badan
## astronaut dipakai supaya tiada badan asal bertindih dengan peralatan.
func tekstur_aksi(aksi: String, angkasa: bool) -> Texture2D:
	if not cutout_aktif() and not _ada_ganti(aksi):
		return null
	for slot in DefRef.SLOTS:
		var id_item: String = str(_slot_item.get(slot, ""))
		if id_item == "":
			continue
		var spec: Dictionary = DefRef.definisi(id_item)
		var aksi_spec = spec.get("aksi", {})
		if typeof(aksi_spec) != TYPE_DICTIONARY:
			continue
		var kunci: String = "%s_%s" % [aksi, "angkasa" if angkasa else "base"]
		var tex = aksi_spec.get(kunci, aksi_spec.get(aksi, null))
		if tex is Texture2D:
			return tex
	return _tekstur_alat_lalai(aksi, angkasa)

## Helai alat lalai (tanpa badan astronaut) untuk set yang tiada tekstur aksi.
func _tekstur_alat_lalai(aksi: String, angkasa: bool) -> Texture2D:
	if aksi == "lombong":
		return DefRef.T_LOMBONG_ALAT
	if aksi == "harvest":
		return DefRef.T_HARVEST_ANGKASA_ALAT if angkasa else DefRef.T_HARVEST_BASE_ALAT
	return null

func _ada_lapisan_aktif() -> bool:
	for lap in _lapisan:
		var sp: Sprite2D = lap.get("sprite")
		if is_instance_valid(sp) and sp.visible:
			return true
	return false

## Selaraskan lapisan badan dengan sprite pemain yang sedang kelihatan.
func _kemas_kini_badan() -> void:
	var pemain: Node = get_parent()
	_sedia_cutout()
	if cutout_aktif():
		for lap in _lapisan:
			var sp_c: Sprite2D = lap.get("sprite")
			if is_instance_valid(sp_c):
				sp_c.visible = false
		if is_instance_valid(_asal_root):
			_asal_root.visible = false
			for sp_a in _asal_spr.values():
				if is_instance_valid(sp_a):
					(sp_a as Sprite2D).visible = false
		if is_instance_valid(_api_spr):
			_api_spr.visible = false
			var root_api := _api_spr.get_parent() as Node2D
			if root_api != null:
				root_api.visible = false
		_kemas_kini_visibiliti_sumber(pemain, true)
		visible = true
		if is_instance_valid(_cutout):
			# Kepala/helmet cut-out kekal dipapar sepanjang masa, termasuk
			# semasa mining/harvest (alat + kesan sahaja, tiada tangan/bahu).
			_cutout.visible = true
			_cutout.call("kemas_kini")
		return
	if is_instance_valid(_cutout):
		_cutout.visible = false
	var keadaan: String = _keadaan_semasa(pemain)
	var diliputi: Dictionary = _slot_diliputi(keadaan)
	for lap in _lapisan:
		var sp: Sprite2D = lap.get("sprite")
		if not is_instance_valid(sp):
			continue
		var pakai: bool = str(_slot_item.get(str(lap.get("slot", "")), "")) == str(lap.get("item_id", ""))
		var keadaan_set: Dictionary = lap.get("keadaan", {})
		var aktif: bool = pakai and keadaan_set.has(keadaan)
		sp.visible = aktif
	_kemas_kini_visibiliti_sumber(pemain, not diliputi.is_empty())
	if pemain == null or not _ada_lapisan_aktif():
		_kemas_kini_bahagian_asal(pemain, keadaan, {})
		_kemas_kini_api(null, keadaan, "", {})
		visible = false
		return
	var sumber: Sprite2D = _sumber_state(pemain)
	if sumber == null:
		_kemas_kini_bahagian_asal(pemain, keadaan, {})
		_kemas_kini_api(null, keadaan, "", {})
		visible = false
		return
	visible = true
	position = sumber.position
	rotation = sumber.rotation
	var skala: Vector2 = sumber.scale
	if sumber.flip_h:
		skala.x = -skala.x
	if sumber.flip_v:
		skala.y = -skala.y
	scale = skala
	_kemas_kini_bahagian_asal(pemain, keadaan, diliputi)
	var keluarga: String = _keluarga_semasa(pemain, keadaan, sumber)
	_kemas_kini_api(sumber, keadaan, keluarga, diliputi)
	var angkasa_aktif: bool = str(sumber.name).to_lower().contains("angkasa")
	for lap in _lapisan:
		var sp2: Sprite2D = lap.get("sprite")
		if not is_instance_valid(sp2) or not sp2.visible:
			continue
		var map = lap.get("pemetaan", {})
		if typeof(map) != TYPE_DICTIONARY or (map as Dictionary).is_empty():
			map = DefRef.PEMETAAN_AURORA
		var kanvas_kiri: float = float(map.get("kanvas_kiri", 0.0))
		var kanvas_atas: float = float(map.get("kanvas_atas", 0.0))
		var kanvas_lebar: float = float(map.get("kanvas_lebar", 1.0))
		var kanvas_tinggi: float = float(map.get("kanvas_tinggi", 1.0))
		var angkasa_w: float = float(map.get("angkasa_w", 0.0))
		var angkasa_h: float = float(map.get("angkasa_h", 0.0))
		var angkasa_kx: float = float(map.get("angkasa_konten_x", 0.0))
		var angkasa_ky: float = float(map.get("angkasa_konten_y", 0.0))
		var angkasa_kw: float = float(map.get("angkasa_konten_w", 0.0))
		var angkasa_kh: float = float(map.get("angkasa_konten_h", 0.0))
		var base_w: float = float(map.get("base_w", 0.0))
		var base_h: float = float(map.get("base_h", 0.0))
		var base_anjak: float = float(map.get("base_anjak_y", 0.0))
		var sx: float = angkasa_kw / maxf(kanvas_lebar, 1.0)
		var sy: float = angkasa_kh / maxf(kanvas_tinggi, 1.0)
		var ax: float = angkasa_kx - kanvas_kiri * sx
		var ay: float = angkasa_ky - kanvas_atas * sy
		var offset_lapisan: Vector2 = lap.get("offset", Vector2.ZERO)
		var rot_asas: float = 0.0 if angkasa_aktif else PI
		var pos_asas: Vector2
		if angkasa_aktif:
			pos_asas = Vector2(
				ax - angkasa_w * 0.5 + sumber.offset.x,
				ay - angkasa_h * 0.5 + sumber.offset.y) + offset_lapisan
		else:
			pos_asas = Vector2(
				base_w - ax - base_w * 0.5 + sumber.offset.x,
				angkasa_h - ay - base_anjak - base_h * 0.5 + sumber.offset.y) + offset_lapisan
		# Animasi setiap bahagian ikut frame dan state astronaut asal.
		var bahagian: String = _bahagian_lapisan(lap)
		var anim: Dictionary = DefRef.ANIMASI_BAHAGIAN.get(keluarga, {}).get(bahagian, {})
		var bingkai: int = maxi(sumber.frame, 0)
		var lihat = anim.get("visible", [])
		if typeof(lihat) == TYPE_ARRAY and not (lihat as Array).is_empty():
			if int((lihat as Array)[clampi(bingkai, 0, (lihat as Array).size() - 1)]) == 0:
				sp2.visible = false
				continue
		var sudut: float = 0.0
		var sudut_data = anim.get("sudut", [])
		if typeof(sudut_data) == TYPE_ARRAY and not (sudut_data as Array).is_empty():
			sudut = deg_to_rad(float((sudut_data as Array)[clampi(bingkai, 0, (sudut_data as Array).size() - 1)]))
		var offset_frame: Vector2 = Vector2.ZERO
		var offset_data = anim.get("offset", [])
		if typeof(offset_data) == TYPE_ARRAY and not (offset_data as Array).is_empty():
			offset_frame = offset_data[clampi(bingkai, 0, (offset_data as Array).size() - 1)]
		var pangsi: Vector2 = _pangsi_bahagian(keluarga, bahagian, sumber)
		sp2.rotation = rot_asas + sudut
		sp2.scale = Vector2(sx, sy)
		sp2.position = pangsi + (pos_asas - pangsi).rotated(sudut) + offset_frame

## Nama keluarga animasi asal untuk keadaan semasa.
func _keluarga_semasa(pemain: Node, keadaan: String, sumber: Sprite2D) -> String:
	if keadaan == "lombong":
		return "lombong"
	if keadaan == "harvest":
		return "harvest_angkasa" if _di_angkasa(pemain) else "harvest_base"
	if sumber != null and sumber.texture != null:
		match sumber.texture.resource_path.get_file():
			"astro_idle_base.png":
				return "idle"
			"astro_walk_base.png":
				return "jalan"
			"astro_float_idle.png":
				return "terapung_idle"
			"astro_float_move.png":
				return "terapung_move"
	if keadaan == "jalan":
		return "jalan"
	if keadaan == "terapung":
		return "terapung_move"
	return "idle"

## Bahagian animasi bagi satu lapisan Aurora (ikut slot dan helai).
func _bahagian_lapisan(lap: Dictionary) -> String:
	var slot: String = str(lap.get("slot", ""))
	if slot == "head":
		return "kepala"
	if slot == "backpack":
		return "belakang"
	if slot == "body":
		return "badan"
	if slot == "leg":
		var sp: Sprite2D = lap.get("sprite")
		var nama: String = ""
		if is_instance_valid(sp) and sp.texture != null:
			nama = sp.texture.resource_path.get_file()
		if nama.contains("right") and not nama.contains("left"):
			return "kaki_kanan"
		return "kaki_kiri"
	return ""

## Titik pusat bahagian dalam koordinat tempatan visual (untuk putaran).
func _pangsi_bahagian(keluarga: String, bahagian: String, sumber: Sprite2D) -> Vector2:
	var part: String = "kaki" if bahagian.begins_with("kaki") else bahagian
	var geo: Dictionary = DefRef.geometri_bahagian(keluarga, part)
	if geo.is_empty() or sumber == null:
		return sumber.offset if sumber != null else Vector2.ZERO
	var cx: float = float(geo.get("x0", 0.0)) + float(geo.get("w", 0.0)) * 0.5
	var cy: float = float(geo.get("y0", 0.0)) + float(geo.get("h", 0.0)) * 0.5
	var fw: float = float(geo.get("fw", 0.0))
	var fh: float = float(geo.get("fh", 0.0))
	return Vector2(cx - fw * 0.5 + sumber.offset.x, cy - fh * 0.5 + sumber.offset.y)

## Mod cut-out aktif secara lalai untuk semua pemain (SP/MP). Mod frame-swap
## lama kekal boleh dipilih dengan meta "gaya_cutout" = false.
func cutout_aktif() -> bool:
	var pemain: Node = get_parent()
	if pemain == null or not is_instance_valid(pemain):
		return true
	if pemain.has_meta("gaya_cutout"):
		return bool(pemain.get_meta("gaya_cutout"))
	return true

func gaya_cutout() -> bool:
	return cutout_aktif()

## Sediakan node visual cut-out (tersembunyi selagi mod cut-out tidak aktif).
func _sedia_cutout() -> void:
	if is_instance_valid(_cutout):
		return
	_cutout = SKRIP_CUTOUT.new()
	_cutout.name = "CutoutVisual"
	_cutout.visible = false
	add_child(_cutout)

## Sediakan node api jetpack (anak berasingan supaya tidak dikira lapisan).
func _sedia_api() -> void:
	if is_instance_valid(_api_spr):
		return
	var root := Node2D.new()
	root.name = "ApiJetpack"
	root.visible = false
	add_child(root)
	var sp := Sprite2D.new()
	sp.name = "Api"
	sp.centered = true
	sp.hframes = 4
	sp.vframes = 1
	sp.visible = false
	sp.z_index = -1
	root.add_child(sp)
	_api_spr = sp

## Papar api jetpack bila Backpack Aurora dipakai dan pemain terbang.
## Helai dan frame ikut state asal: terapung_move = api panjang + percikan,
## terapung_idle = api kecil.
func _kemas_kini_api(sumber: Sprite2D, keadaan: String, keluarga: String, diliputi: Dictionary) -> void:
	if not is_instance_valid(_api_spr):
		return
	var root := _api_spr.get_parent() as Node2D
	if root == null:
		return
	var aktif: bool = keadaan == "terapung" and diliputi.has("backpack") \
			and sumber != null and (keluarga == "terapung_idle" or keluarga == "terapung_move")
	root.visible = aktif
	_api_spr.visible = aktif
	if not aktif:
		return
	_api_spr.texture = DefRef.T_API_TERBANG if keluarga == "terapung_move" else DefRef.T_API_TERAPUNG
	_api_spr.hframes = 4
	_api_spr.vframes = 1
	_api_spr.frame = clampi(sumber.frame, 0, 3)
	_api_spr.position = sumber.offset
	_api_spr.rotation = 0.0
	_api_spr.scale = Vector2.ONE

## Node pengusung tekstur bahagian asal yang dipotong ikut bahagian.
func _sedia_bahagian_asal() -> void:
	if is_instance_valid(_asal_root):
		return
	_asal_root = Node2D.new()
	_asal_root.name = "BahagianAsal"
	_asal_root.visible = false
	add_child(_asal_root)
	for part in URUTAN_ASAL:
		var sp := Sprite2D.new()
		sp.name = "Asal_%s" % str(part)
		sp.centered = true
		sp.visible = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_asal_root.add_child(sp)
		_asal_spr[str(part)] = sp

## Tunjuk bahagian asal untuk slot badan yang tidak dipakai; bahagian yang
## dipakai diganti lapisan Aurora dan bahagian asalnya disembunyikan.
func _kemas_kini_bahagian_asal(pemain: Node, keadaan: String, diliputi: Dictionary) -> void:
	if not is_instance_valid(_asal_root):
		_sedia_bahagian_asal()
	if not is_instance_valid(_asal_root):
		return
	if pemain == null or diliputi.is_empty():
		_asal_root.visible = false
		for sp in _asal_spr.values():
			if is_instance_valid(sp):
				(sp as Sprite2D).visible = false
		return
	var sumber: Sprite2D = null
	var keluarga: String = ""
	var alat := pemain.get_node_or_null("SpriteAlat") as Sprite2D
	var lombong := pemain.get_node_or_null("SpriteLombong") as Sprite2D
	if alat != null and alat.visible:
		sumber = alat
		keluarga = "harvest_angkasa" if _di_angkasa(pemain) else "harvest_base"
	elif lombong != null and lombong.visible:
		sumber = lombong
		keluarga = "lombong"
	else:
		sumber = _sumber_state(pemain)
		if sumber != null and sumber.texture != null:
			var nama: String = sumber.texture.resource_path.get_file()
			match nama:
				"astro_idle_base.png":
					keluarga = "idle"
				"astro_walk_base.png":
					keluarga = "jalan"
				"astro_float_idle.png":
					keluarga = "terapung_idle"
				"astro_float_move.png":
					keluarga = "terapung_move"
				_:
					if keadaan == "idle":
						keluarga = "idle"
					elif keadaan == "jalan":
						keluarga = "jalan"
					elif keadaan == "terapung":
						keluarga = "terapung_move"
	if sumber == null or keluarga == "":
		_asal_root.visible = false
		for sp in _asal_spr.values():
			if is_instance_valid(sp):
				(sp as Sprite2D).visible = false
		return
	var sumber_state := _sumber_state(pemain)
	if sumber_state != null and sumber == sumber_state:
		_asal_root.position = Vector2.ZERO
		_asal_root.rotation = 0.0
		_asal_root.scale = Vector2.ONE
	else:
		_asal_root.transform = transform.affine_inverse() * (sumber as Node2D).transform
	_asal_root.visible = true
	for part in URUTAN_ASAL:
		var sp2: Sprite2D = _asal_spr.get(str(part))
		if not is_instance_valid(sp2):
			continue
		var slot: String = str(PART_SLOT.get(part, ""))
		if diliputi.has(slot):
			sp2.visible = false
			continue
		var tex: Texture2D = DefRef.tekstur_bahagian(keluarga, str(part))
		if tex == null:
			sp2.visible = false
			continue
		var geo: Dictionary = DefRef.geometri_bahagian(keluarga, str(part))
		var n: int = maxi(int(geo.get("n", 1)), 1)
		var fw: float = float(geo.get("fw", 1.0))
		var fh: float = float(geo.get("fh", 1.0))
		var x0: float = float(geo.get("x0", 0.0))
		var y0: float = float(geo.get("y0", 0.0))
		var cw: float = float(geo.get("w", 1.0))
		var ch: float = float(geo.get("h", 1.0))
		sp2.texture = tex
		sp2.hframes = n
		sp2.vframes = 1
		sp2.frame = clampi(sumber.frame, 0, n - 1)
		sp2.centered = true
		sp2.flip_h = sumber.flip_h
		sp2.flip_v = sumber.flip_v
		sp2.offset = sumber.offset + Vector2(x0 + cw * 0.5 - fw * 0.5, y0 + ch * 0.5 - fh * 0.5)
		sp2.position = Vector2.ZERO
		sp2.rotation = 0.0
		sp2.scale = Vector2.ONE
		sp2.visible = true

## Sprite sumber ikut state aktif (bukan ikut visible).
func _sumber_state(pemain: Node) -> Sprite2D:
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	var base := pemain.get_node_or_null("SpriteBase") as Sprite2D
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa != null:
			if str(semasa.name).to_lower().contains("angkasa"):
				if angkasa != null:
					return angkasa
			elif base != null:
				return base
	if angkasa != null and angkasa.visible and angkasa.texture != null:
		return angkasa
	if base != null and base.visible and base.texture != null:
		return base
	return angkasa if angkasa != null else base

## Sorok sprite asal penuh bila ada bahagian badan diganti; pulihkan bila
## tiada. Semasa aksi alat, skrip alat sendiri yang mengurus sembunyinya.
func _kemas_kini_visibiliti_sumber(pemain: Node, ada_ganti: bool) -> void:
	if pemain == null:
		return
	if _aksi_alat_aktif(pemain):
		_sumber_disembunyi.clear()
		return
	if ada_ganti:
		for nama in ["SpriteAngkasa", "SpriteBase"]:
			var spr := pemain.get_node_or_null(str(nama)) as CanvasItem
			if spr != null and spr.visible:
				spr.visible = false
				if not _sumber_disembunyi.has(str(nama)):
					_sumber_disembunyi.append(str(nama))
		return
	if _sumber_disembunyi.is_empty():
		return
	var sumber := _sumber_state(pemain)
	if sumber != null and _sumber_disembunyi.has(str(sumber.name)):
		sumber.visible = true
	_sumber_disembunyi.clear()

func _aksi_alat_aktif(pemain: Node) -> bool:
	for nama in ["SpriteLombong", "SpriteAlat"]:
		var alat := pemain.get_node_or_null(str(nama)) as CanvasItem
		if alat != null and alat.visible:
			return true
	return false

func _kemas_kini_sarung() -> void:
	# Glove tidak lagi dipaparkan dalam animasi mining dan harvest (semua mod).
	for ent in _sarung:
		var sp: Sprite2D = ent.get("sprite")
		if not is_instance_valid(sp):
			continue
		sp.visible = false
		var pakai: bool = str(_slot_item.get(str(ent.get("slot", "")), "")) == str(ent.get("item_id", ""))
		if not pakai:
			continue
		var layer: Dictionary = ent.get("layer", {})
		var ibu := sp.get_parent() as Sprite2D
		var titik_data = layer.get("titik_tangan", Vector2.ZERO)
		var titik := Vector2.ZERO
		if typeof(titik_data) == TYPE_ARRAY and (titik_data as Array).size() > 0:
			var bingkai: int = 0
			if ibu != null:
				bingkai = clampi(ibu.frame, 0, (titik_data as Array).size() - 1)
			titik = titik_data[bingkai]
		elif typeof(titik_data) == TYPE_VECTOR2:
			titik = titik_data
		var sel: Vector2 = layer.get("sel", Vector2.ZERO)
		var tengah: Vector2 = layer.get("tengah", Vector2.ZERO)
		var skala: float = float(layer.get("skala", 1.0))
		sp.position = titik - sel * 0.5 - tengah * skala
