extends Node2D

## Pengurus visual equipment berdata: membaca item yang dipakai bagi setiap
## slot (body/head/leg/hand/backpack), memilih lapisan tekstur ikut keadaan
## (idle/jalan/terapung/lombong/harvest), menyalin transform sprite sumber, dan
## mengurus tekstur aksi serta sarung tangan. Tiada semakan keras nama set.
## Dikongsi SP/MP; node ini dinamakan "AuroraVisual" untuk keserasian.

const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const SHADER_TOPENG: Shader = preload("res://scene/astro/topeng_sumber.gdshader")
const SLOT_BADAN_WAJIB: Array = ["body", "head", "leg", "backpack"]
const MAKS_TOPENG: int = 8
const META_SLOT: String = "peralatan_slot"
const META_MASK: String = "aurora_dipasang"

var _slot_item: Dictionary = {}
var _mask: int = 0
var _lapisan: Array = []
var _sarung: Array = []
var _sumber_disembunyi: Array = []
var _bahan_sumber: Dictionary = {}

func _ready() -> void:
	z_index = 1
	# Jalankan selepas sprite/state/MP mengemas kini visibility supaya sprite
	# asal tidak sempat muncul di bawah equipment pada bingkai yang sama.
	process_priority = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	# Kekalkan item set lain; hanya slot Aurora dikemas kini ikut topeng.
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
	var pemain: Node = get_parent()
	if update_meta and pemain != null:
		pemain.set_meta(META_SLOT, _slot_item.duplicate())
		pemain.set_meta(META_MASK, _mask)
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
						"topeng": layer.get("topeng", []),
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

func _liputan_penuh(keadaan: String) -> bool:
	for slot in SLOT_BADAN_WAJIB:
		var id_item: String = str(_slot_item.get(slot, ""))
		if id_item == "":
			return false
		var spec: Dictionary = DefRef.definisi(id_item)
		if spec.is_empty():
			return false
		var ada: bool = false
		for layer in _lapisan_keadaan(spec, keadaan):
			if typeof(layer) == TYPE_DICTIONARY \
					and str(layer.get("peranan", "badan")) == "badan" \
					and bool(layer.get("ganti_sumber", false)):
				ada = true
				break
		if not ada:
			return false
	return true

## Benar bila semua bahagian badan (body/head/leg/backpack) bertutup penuh.
func badan_lengkap() -> bool:
	return _liputan_penuh(_keadaan_semasa(get_parent()))

## Benar bila ada sekurang-kurangnya satu lapisan badan berganti_sumber aktif.
func _ada_ganti(keadaan: String) -> bool:
	for slot in _slot_item.keys():
		var id_item: String = str(_slot_item[slot])
		var spec: Dictionary = DefRef.definisi(id_item)
		if spec.is_empty():
			continue
		for layer in _lapisan_keadaan(spec, keadaan):
			if typeof(layer) == TYPE_DICTIONARY \
					and str(layer.get("peranan", "badan")) == "badan" \
					and bool(layer.get("ganti_sumber", false)):
				return true
	return false

## Tekstur aksi (drill/harvest) daripada spesifikasi item yang dipakai, atau null.
## Bila ada mana-mana lapisan badan berganti_sumber, helai alat tanpa badan
## astronaut dipakai supaya tiada badan asal bertindih dengan peralatan.
func tekstur_aksi(aksi: String, angkasa: bool) -> Texture2D:
	if not _ada_ganti(aksi):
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
	var keadaan: String = _keadaan_semasa(pemain)
	var ganti_aktif: Array = []
	for lap in _lapisan:
		var sp: Sprite2D = lap.get("sprite")
		if not is_instance_valid(sp):
			continue
		var pakai: bool = str(_slot_item.get(str(lap.get("slot", "")), "")) == str(lap.get("item_id", ""))
		var keadaan_set: Dictionary = lap.get("keadaan", {})
		var aktif: bool = pakai and keadaan_set.has(keadaan)
		sp.visible = aktif
		if aktif and bool(lap.get("ganti_sumber", false)):
			var daftar = lap.get("topeng", [])
			if typeof(daftar) != TYPE_ARRAY or (daftar as Array).is_empty():
				daftar = [sp.texture]
			for tex_topeng in daftar:
				if not (tex_topeng is Texture2D):
					continue
				var sudah: bool = false
				for ada in ganti_aktif:
					if (ada as Dictionary).get("tekstur") == tex_topeng:
						sudah = true
						break
				if not sudah:
					ganti_aktif.append({"sprite": sp, "tekstur": tex_topeng})
	_kemas_kini_visibiliti_sumber(pemain, keadaan)
	if pemain == null or not _ada_lapisan_aktif():
		_pasang_topeng_sumber(pemain, [], keadaan)
		visible = false
		return
	var sumber: Sprite2D = _sumber_state(pemain)
	if sumber == null:
		_pasang_topeng_sumber(pemain, [], keadaan)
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
	var angkasa_aktif: bool = str(sumber.name).to_lower().contains("angkasa")
	for lap in _lapisan:
		var sp: Sprite2D = lap.get("sprite")
		if not is_instance_valid(sp) or not sp.visible:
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
		if angkasa_aktif:
			sp.rotation = 0.0
			sp.scale = Vector2(sx, sy)
			sp.position = Vector2(
				ax - angkasa_w * 0.5 + sumber.offset.x,
				ay - angkasa_h * 0.5 + sumber.offset.y) + offset_lapisan
		else:
			sp.rotation = PI
			sp.scale = Vector2(sx, sy)
			sp.position = Vector2(
				base_w - ax - base_w * 0.5 + sumber.offset.x,
				angkasa_h - ay - base_anjak - base_h * 0.5 + sumber.offset.y) + offset_lapisan
	_pasang_topeng_sumber(pemain, ganti_aktif, keadaan)

## Pasang topeng pada sprite asal: setiap piksel yang diliputi lapisan
## ganti_sumber aktif dipotong, bahagian tanpa peralatan kekal.
func _pasang_topeng_sumber(pemain: Node, ganti_aktif: Array, keadaan: String) -> void:
	if pemain == null:
		return
	var tutup_penuh: bool = _liputan_penuh(keadaan)
	var guna: bool = not tutup_penuh and not ganti_aktif.is_empty()
	for nama in ["SpriteAngkasa", "SpriteBase"]:
		var spr := pemain.get_node_or_null(str(nama)) as Sprite2D
		if spr == null:
			continue
		if not guna:
			spr.material = null
			continue
		var bahan: ShaderMaterial = _bahan_sumber.get(str(nama))
		if bahan == null:
			bahan = ShaderMaterial.new()
			bahan.shader = SHADER_TOPENG
			_bahan_sumber[str(nama)] = bahan
		bahan.set_shader_parameter("arah_flip", Vector2(
			-1.0 if spr.flip_h else 1.0, -1.0 if spr.flip_v else 1.0))
		var jumlah: int = mini(ganti_aktif.size(), MAKS_TOPENG)
		var saiz: Array = []
		var baris1: Array = []
		var baris2: Array = []
		for i in range(MAKS_TOPENG):
			if i < jumlah:
				var lap: Dictionary = ganti_aktif[i]
				var sp: Sprite2D = lap.get("sprite")
				var tex: Texture2D = lap.get("tekstur", sp.texture)
				bahan.set_shader_parameter("topeng%d" % i, tex)
				var ukuran: Vector2 = tex.get_size()
				saiz.append(ukuran)
				var sudut: float = sp.rotation
				var c: float = cos(sudut)
				var s: float = sin(sudut)
				var sx: float = sp.scale.x if absf(sp.scale.x) > 0.00001 else 0.00001
				var sy: float = sp.scale.y if absf(sp.scale.y) > 0.00001 else 0.00001
				var p: Vector2 = sp.position
				var a: float = c / sx
				var b: float = s / sx
				var e: float = -s / sy
				var f: float = c / sy
				baris1.append(Vector4(a, b, -(a * p.x + b * p.y), 0.0))
				baris2.append(Vector4(e, f, -(e * p.x + f * p.y), 0.0))
			else:
				saiz.append(Vector2.ONE)
				baris1.append(Vector4.ZERO)
				baris2.append(Vector4.ZERO)
		bahan.set_shader_parameter("bilangan_topeng", jumlah)
		bahan.set_shader_parameter("saiz_topeng", saiz)
		bahan.set_shader_parameter("baris1", baris1)
		bahan.set_shader_parameter("baris2", baris2)
		spr.material = bahan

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

func _kemas_kini_visibiliti_sumber(pemain: Node, keadaan: String) -> void:
	if pemain == null:
		return
	var lengkap: bool = _liputan_penuh(keadaan)
	if lengkap:
		for nama in ["SpriteAngkasa", "SpriteBase"]:
			var spr := pemain.get_node_or_null(str(nama)) as CanvasItem
			if spr != null and spr.visible:
				spr.visible = false
				if not _sumber_disembunyi.has(str(nama)):
					_sumber_disembunyi.append(str(nama))
		return
	# Semasa lombong/harvest, helai alat tanpa badan dipakai bila ada lapisan
	# badan berganti_sumber. Kekalkan sprite badan asal (bertopeng) kelihatan
	# supaya badan tidak hilang bila peralatan tidak meliputi semua bahagian.
	if _aksi_alat_aktif(pemain) and _ada_ganti(keadaan):
		var sumber_aksi := _sumber_state(pemain)
		if sumber_aksi != null and not sumber_aksi.visible:
			sumber_aksi.visible = true
		_sumber_disembunyi.clear()
		return
	if _sumber_disembunyi.is_empty():
		return
	if _aksi_alat_aktif(pemain):
		_sumber_disembunyi.clear()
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
	for ent in _sarung:
		var sp: Sprite2D = ent.get("sprite")
		if not is_instance_valid(sp):
			continue
		var pakai: bool = str(_slot_item.get(str(ent.get("slot", "")), "")) == str(ent.get("item_id", ""))
		sp.visible = pakai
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
