extends "res://server/server_research.gd"

## Modul kilang angkasa server (Part 8): plan/bina/baiki/HP/roboh kilang,
## hologram dan pembinaan kapal authoritatif. Klien hanya hantar input;
## server sahkan bahan, potong inventori pemain sekali sahaja, jalankan masa
## bina dan cipta kapal dalam server_kapal. State disimpan dalam
## factory_state.json dan factory_plan_state.json.

const FAIL_FACTORY := "user://factory_state.json"
const FAIL_FACTORY_PLAN := "user://factory_plan_state.json"
const FACTORY_SCENE := "res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn"
const JARAK_FACTORY := 8.0
const JARAK_AKSI_FACTORY := 200.0
const JARAK_HOLOGRAM_SERVER := 24.0
const MASA_BINA_KAPAL := 3.0
const SAIZ_DEWAN := 128.0
const OFSET_HOLOGRAM := Vector2(0.0, 4.0)
const SELANG_SIAR_FACTORY := 0.1
const SELANG_SIMPAN_FACTORY := 1.0
## Kos bina kilang, sama dengan SpaceFactoryActual.kos_bina().
const KOS_FACTORY: Array = [
	{"id": "item_0001", "nama": "Basic Iron Ore", "jumlah": 20,
		"ikon_path": "res://scene/Item/0001BasicIronOre/Image_959.png",
		"scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn"},
	{"id": "item_0003", "nama": "Raw Silica", "jumlah": 10,
		"ikon_path": "res://scene/Item/0003RawSilica/Image_495.png",
		"scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn"},
	{"id": "item_0009", "nama": "Steel", "jumlah": 10,
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn"},
]

var _factory: Array = [] # Array of {x, y, hp, hologram}
var _plan_factory: Array = [] # Array of {x, y}
var _masa_factory_siar := 0.0
var _masa_factory_simpan := 0.0

# ----------------------------------------------------------
# Cari / state
# ----------------------------------------------------------
func _factory_default_hologram() -> Dictionary:
	return {"jenis": "", "pemilik": "", "aktif": false, "membina": false, "kemajuan": 0.0}

func _factory_hologram_bersih(mentah) -> Dictionary:
	var h := _factory_default_hologram()
	if typeof(mentah) != TYPE_DICTIONARY:
		return h
	var jenis := str(mentah.get("jenis", ""))
	if not KOS_KAPAL.has(jenis):
		jenis = ""
	h["jenis"] = jenis
	h["pemilik"] = str(mentah.get("pemilik", ""))
	h["aktif"] = bool(mentah.get("aktif", false)) and jenis != ""
	h["membina"] = bool(mentah.get("membina", false)) and bool(h["aktif"])
	h["kemajuan"] = clampf(float(mentah.get("kemajuan", 0.0)), 0.0, 1.0) if bool(h["membina"]) else 0.0
	return h

func _factory_bersih(mentah) -> Array:
	var hasil: Array = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	for e in mentah:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := maxi(1, int(e.get("hp", RepairStrukturRef.HP_LALAI)))
		hasil.append({
			"x": pos.x, "y": pos.y, "hp": hp_val,
			"hologram": _factory_hologram_bersih(e.get("hologram", {})),
		})
	return hasil

func _factory_nod(pos: Vector2) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if (n as Node2D).global_position.distance_to(pos) <= JARAK_FACTORY:
			return n as Node2D
	return null

func _factory_keadaan(pos: Vector2) -> Dictionary:
	for s in _factory:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= JARAK_FACTORY:
			return s
	return {}

func _factory_payload(s: Dictionary) -> Dictionary:
	return {
		"type": "kesan", "kesan": "factory_state",
		"x": float(s.get("x", 0.0)), "y": float(s.get("y", 0.0)),
		"hologram": (s.get("hologram", _factory_default_hologram()) as Dictionary).duplicate(true),
	}

func _hantar_factory_state_kepada(id: int, s: Dictionary) -> void:
	if s.is_empty():
		return
	_hantar(id, _factory_payload(s))

func _siar_factory_state(s: Dictionary) -> void:
	if s.is_empty():
		return
	var data := _factory_payload(s)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), data)

func _siar_factory_state_semua() -> void:
	for s in _factory:
		if typeof(s) == TYPE_DICTIONARY:
			_siar_factory_state(s)

func _factory_ralat(id: int, mesej: String) -> void:
	_hantar(id, {"type": "kesan", "kesan": "factory_ralat", "mesej": mesej})

# ----------------------------------------------------------
# Muat / simpan
# ----------------------------------------------------------
func _muat_factory() -> void:
	_factory.clear()
	if FileAccess.file_exists(FAIL_FACTORY):
		var f := FileAccess.open(FAIL_FACTORY, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				_factory = _factory_bersih(data.get("factory", []))
			elif typeof(data) == TYPE_ARRAY:
				_factory = _factory_bersih(data)
	_factory = _factory_bersih(_factory)
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load(FACTORY_SCENE) as PackedScene
	for e in _factory:
		if scene == null or induk == null:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := maxi(1, int(e.get("hp", RepairStrukturRef.HP_LALAI)))
		var rot_val := int(e.get("rot", 0))
		var kilang := scene.instantiate() as Node2D
		induk.add_child(kilang)
		kilang.global_position = pos
		kilang.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(kilang)
		kilang.set_meta("server_spawned", true)
		var hpmax := RepairStrukturRef.hp_maks(kilang)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		kilang.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		kilang.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d kilang angkasa dimuatkan" % _factory.size())

func _simpan_factory() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for n in _dunia.get_tree().get_nodes_in_group("SpaceFactory"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		for s in _factory:
			if typeof(s) != TYPE_DICTIONARY:
				continue
			if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to((n as Node2D).global_position) <= JARAK_FACTORY:
				s["hp"] = hp_val
	for s in _factory:
		if typeof(s) == TYPE_DICTIONARY:
			s["hp"] = maxi(1, int(s.get("hp", RepairStrukturRef.HP_LALAI)))
			s["hologram"] = _factory_hologram_bersih(s.get("hologram", {}))
	var f := FileAccess.open(FAIL_FACTORY, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"factory": _factory}))
	f.close()

func _muat_factory_plan() -> void:
	_plan_factory.clear()
	if not FileAccess.file_exists(FAIL_FACTORY_PLAN):
		return
	var f := FileAccess.open(FAIL_FACTORY_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_factory.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_factory_plan() -> void:
	var f := FileAccess.open(FAIL_FACTORY_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_factory))
	f.close()

# ----------------------------------------------------------
# Bahan / kapal dalam kilang
# ----------------------------------------------------------
func _factory_jumlah_kos(item: Dictionary) -> int:
	if item.has("diperlukan"):
		return int(item.get("diperlukan", 0))
	return int(item.get("jumlah", 0))

func _factory_item_bahan(item: Dictionary) -> Dictionary:
	return {
		"id": str(item.get("id", "")),
		"nama": str(item.get("nama", "Item")),
		"ikon_path": str(item.get("ikon_path", "")),
		"scene_path": str(item.get("scene_path", "")),
	}

func _factory_pulangkan_kos(email: String, kos: Array) -> void:
	if email == "":
		return
	for item in kos:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var jum := _factory_jumlah_kos(item)
		if jum > 0:
			_inventori_tambah(email, _factory_item_bahan(item), jum)

func _factory_tolak_kos(email: String, kos: Array) -> bool:
	for item in kos:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if _inventori_bilangan(email, str(item.get("id", ""))) < _factory_jumlah_kos(item):
			return false
	var ditolak: Array = []
	for item in kos:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var jum := _factory_jumlah_kos(item)
		if jum <= 0:
			continue
		if _tolak_bahan_inventori(email, str(item.get("id", "")), jum):
			ditolak.append({"item": item, "jum": jum})
		else:
			for d in ditolak:
				_inventori_tambah(email, _factory_item_bahan(d["item"]), int(d["jum"]))
			return false
	return true

## Kapal berada di dalam kawasan kilang (kotak dewan 128x128).
func _kapal_dalam_kilang_server(pos: Vector2) -> bool:
	var pusat: Vector2 = _factory_pusat_untuk_titik(pos)
	return is_finite(pusat.x) and is_finite(pusat.y)

## Pusat kilang yang mengandungi titik pos, atau Vector2(INF, INF) bila tiada.
func _factory_pusat_untuk_titik(pos: Vector2) -> Vector2:
	for s in _factory:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var pusat := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
		if pusat.distance_to(pos) <= SAIZ_DEWAN * 0.5:
			return pusat
	return Vector2(INF, INF)

## Bilangan kapal yang sedang berada dalam kilang pada pusat itu (semua jenis).
func _factory_bil_kapal(pusat: Vector2) -> int:
	var jumlah: int = 0
	for kid in _kapal.keys():
		var kk = _kapal[kid]
		if typeof(kk) != TYPE_DICTIONARY:
			continue
		if Vector2(float(kk.get("x", 0.0)), float(kk.get("y", 0.0))).distance_to(pusat) <= SAIZ_DEWAN * 0.5:
			jumlah += 1
	return jumlah

## Sudah ada kapal di dalam kilang ini? (peraturan singleplayer: satu kapal).
func _factory_ada_kapal(pos: Vector2) -> bool:
	for kid in _kapal.keys():
		var kk: Dictionary = _kapal[kid]
		if Vector2(float(kk["x"]), float(kk["y"])).distance_to(pos) <= SAIZ_DEWAN * 0.5:
			return true
	return false

# ----------------------------------------------------------
# Plan / bina / baiki / roboh kilang
# ----------------------------------------------------------
func _factory_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_factory:
		if typeof(p) == TYPE_DICTIONARY and Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_FACTORY:
			return
	_plan_factory.append({"x": pos.x, "y": pos.y})
	_simpan_factory_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "factory_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _factory_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_factory.size():
		if Vector2(float(_plan_factory[i]["x"]), float(_plan_factory[i]["y"])).distance_to(pos) <= JARAK_FACTORY:
			_plan_factory.remove_at(i)
		else:
			i += 1
	_simpan_factory_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "factory_plan_hapus", "x": pos.x, "y": pos.y})

func _factory_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"})
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > JARAK_AKSI_FACTORY:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_factory:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_FACTORY:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _factory:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= JARAK_FACTORY:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	if not _factory_tolak_kos(email, KOS_FACTORY):
		_hantar_inventori(id)
		_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
		return
	var scene := load(FACTORY_SCENE) as PackedScene
	if scene == null:
		_factory_pulangkan_kos(email, KOS_FACTORY)
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var kilang := scene.instantiate() as Node2D
	induk.add_child(kilang)
	kilang.global_position = pos
	kilang.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(kilang)
	kilang.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(kilang)
	if hp_maks < 1:
		hp_maks = RepairStrukturRef.HP_LALAI
	kilang.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	kilang.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_factory.size():
		if Vector2(float(_plan_factory[i]["x"]), float(_plan_factory[i]["y"])).distance_to(pos) <= JARAK_FACTORY:
			_plan_factory.remove_at(i)
		else:
			i += 1
	_simpan_factory_plan()
	var entry := {"x": pos.x, "y": pos.y, "hp": hp_maks, "hologram": _factory_default_hologram(), "rot": rotasi}
	_factory.append(entry)
	_simpan_factory()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "factory_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "factory_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
			_hantar(cid, _factory_payload(entry))
	print("[Server] Kilang angkasa dibina di ", pos)

func _factory_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kilang := _factory_nod(pos)
	if kilang == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(kilang.global_position) > JARAK_AKSI_FACTORY:
			return
	if not RepairStrukturRef.rosak(kilang):
		return
	var kos: Array = RepairStrukturRef.kos_repair(kilang, _faktor_repair_struktur_email(email))
	for d in kos:
		if _inventori_bilangan(email, str(d.get("id", ""))) < int(d.get("diperlukan", 0)):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup"})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d.get("id", "")), int(d.get("diperlukan", 0))):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik.get("diperlukan", 0)))
			_hantar_inventori(id)
			return
	var hp_maks := RepairStrukturRef.hp_maks(kilang)
	kilang.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _factory:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_FACTORY:
			s["hp"] = hp_maks
	_simpan_factory()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "factory_hp", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks})

func _factory_set_hp(pos: Vector2, hp: int) -> void:
	var kilang := _factory_nod(pos)
	var hp_maks := RepairStrukturRef.HP_LALAI
	if kilang != null:
		kilang.set_meta(RepairStrukturRef.KUNCI_HP, hp)
		hp_maks = RepairStrukturRef.hp_maks(kilang)
	else:
		for s in _factory:
			if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_FACTORY:
				hp_maks = maxi(1, int(s.get("hp", RepairStrukturRef.HP_LALAI)))
				break
	for s in _factory:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_FACTORY:
			s["hp"] = hp
	_simpan_factory()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "factory_hp", "x": pos.x, "y": pos.y, "hp": hp, "hp_maks": hp_maks})

func _factory_hapus_state(pos: Vector2) -> void:
	var i := 0
	while i < _factory.size():
		if typeof(_factory[i]) == TYPE_DICTIONARY and Vector2(float(_factory[i]["x"]), float(_factory[i]["y"])).distance_to(pos) <= JARAK_FACTORY:
			_factory.remove_at(i)
		else:
			i += 1
	_simpan_factory()

func _factory_hancur_server(pos: Vector2) -> void:
	var kilang := _factory_nod(pos)
	if kilang != null:
		PowerGrid.nyahdaftar_perabot(kilang)
		if not kilang.is_queued_for_deletion():
			kilang.queue_free()
	_factory_hapus_state(pos)
	PowerGrid.tanda_kotor_semua("factory_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "factory_hapus", "x": pos.x, "y": pos.y, "rosak": true})
	_hantar_power()
	print("[Server] Kilang angkasa musnah di ", pos)

func _factory_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var kilang := _factory_nod(pos)
	if kilang == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(kilang.global_position) > JARAK_AKSI_FACTORY:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(kilang)
	var entry := _factory_keadaan(pos)
	if not damaged:
		_factory_pulangkan_kos(email, KOS_FACTORY)
	# Hologram yang sudah dibayar tetapi belum siap dibina dipulangkan.
	if not entry.is_empty():
		var h: Dictionary = entry.get("hologram", {})
		if bool(h.get("aktif", false)) and not bool(h.get("membina", false)):
			var jenis := str(h.get("jenis", ""))
			if KOS_KAPAL.has(jenis):
				_factory_pulangkan_kos(email, KOS_KAPAL[jenis])
	var spos := kilang.global_position
	PowerGrid.nyahdaftar_perabot(kilang)
	if not kilang.is_queued_for_deletion():
		kilang.queue_free()
	_factory_hapus_state(spos)
	PowerGrid.tanda_kotor_semua("factory_roboh")
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "factory_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	_hantar_power()

# ----------------------------------------------------------
# Craft / hologram / bina kapal
# ----------------------------------------------------------
func _factory_craft(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var entry := _factory_keadaan(pos)
	if entry.is_empty():
		_factory_ralat(id, "kilang tiada")
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > JARAK_AKSI_FACTORY:
			_factory_ralat(id, "terlalu jauh")
			return
	var h: Dictionary = entry.get("hologram", _factory_default_hologram())
	if bool(h.get("aktif", false)) or bool(h.get("membina", false)):
		_factory_ralat(id, "hologram sedang aktif")
		return
	var jenis := str(data.get("jenis", ""))
	if not KOS_KAPAL.has(jenis):
		_factory_ralat(id, "blueprint tidak wujud")
		return
	var kos: Array = KOS_KAPAL[jenis]
	if not _factory_tolak_kos(email, kos):
		_hantar_inventori(id)
		_factory_ralat(id, "bahan tak cukup")
		return
	entry["hologram"] = {
		"jenis": jenis, "pemilik": email,
		"aktif": true, "membina": false, "kemajuan": 0.0,
	}
	_simpan_factory()
	_hantar_inventori(id)
	_siar_factory_state(entry)
	print("[Server] Hologram %s disediakan di %s" % [jenis, pos])

func _factory_hologram_batal(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var entry := _factory_keadaan(pos)
	if entry.is_empty():
		return
	var h: Dictionary = entry.get("hologram", _factory_default_hologram())
	if not bool(h.get("aktif", false)) or bool(h.get("membina", false)):
		return
	var jenis := str(h.get("jenis", ""))
	if KOS_KAPAL.has(jenis):
		_factory_pulangkan_kos(email, KOS_KAPAL[jenis])
	entry["hologram"] = _factory_default_hologram()
	_simpan_factory()
	_hantar_inventori(id)
	_siar_factory_state(entry)

func _factory_hologram_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var entry := _factory_keadaan(pos)
	if entry.is_empty():
		_factory_ralat(id, "kilang tiada")
		return
	var h: Dictionary = entry.get("hologram", _factory_default_hologram())
	if not bool(h.get("aktif", false)) or bool(h.get("membina", false)):
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		var pos_holo := pos + OFSET_HOLOGRAM
		if ppos.distance_to(pos_holo) > JARAK_HOLOGRAM_SERVER:
			_factory_ralat(id, "dekatkan diri dengan hologram")
			return
	if _factory_ada_kapal(pos):
		_factory_ralat(id, "A ship is already in the factory")
		return
	h["membina"] = true
	h["kemajuan"] = 0.0
	entry["hologram"] = h
	_masa_factory_siar = 0.0
	_masa_factory_simpan = 0.0
	_simpan_factory()
	_siar_factory_state(entry)

func _factory_selesai_bina(s: Dictionary) -> void:
	var h: Dictionary = s.get("hologram", _factory_default_hologram())
	var jenis := str(h.get("jenis", ""))
	var pemilik := str(h.get("pemilik", ""))
	var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))) + OFSET_HOLOGRAM
	s["hologram"] = _factory_default_hologram()
	_simpan_factory()
	_siar_factory_state(s)
	if not KOS_KAPAL.has(jenis):
		return
	var kid := _kapal_cipta(jenis, pos, pemilik)
	if kid <= 0:
		return
	_hantar_kapal()
	_siar_kesan({"type": "kesan", "kesan": "kapal_bina", "id": kid,
		"jenis": jenis, "x": pos.x, "y": pos.y})
	siar_bunyi("dapat_item", pos, -4.0, 1.0, true, -1)
	print("[Server] Kapal %s (id=%d) siap dibina di %s" % [jenis, kid, pos])

func _tick_factory(delta: float) -> void:
	if _factory.is_empty():
		return
	var ada_bina := false
	for s in _factory:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var h = s.get("hologram", {})
		if typeof(h) != TYPE_DICTIONARY:
			continue
		if not bool(h.get("membina", false)):
			continue
		ada_bina = true
		h["kemajuan"] = clampf(float(h.get("kemajuan", 0.0)) + delta / MASA_BINA_KAPAL, 0.0, 1.0)
		if float(h["kemajuan"]) >= 1.0 - 0.0001:
			_factory_selesai_bina(s)
	if not ada_bina:
		_masa_factory_siar = 0.0
		_masa_factory_simpan = 0.0
		return
	_masa_factory_siar += delta
	_masa_factory_simpan += delta
	if _masa_factory_siar >= SELANG_SIAR_FACTORY:
		_masa_factory_siar = 0.0
		_siar_factory_state_semua()
	if _masa_factory_simpan >= SELANG_SIMPAN_FACTORY:
		_masa_factory_simpan = 0.0
		_simpan_factory()

# ----------------------------------------------------------
# State untuk snapshot
# ----------------------------------------------------------
func _factory_snapshot() -> Array:
	var senarai: Array = []
	for s in _factory:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
		var hp_val := int(s.get("hp", RepairStrukturRef.HP_LALAI))
		var kilang := _factory_nod(pos)
		var hp_maks := RepairStrukturRef.hp_maks(kilang) if kilang != null else maxi(RepairStrukturRef.HP_LALAI, hp_val)
		senarai.append({
			"x": pos.x, "y": pos.y, "hp": hp_val, "hp_maks": hp_maks,
			"hologram": _factory_hologram_bersih(s.get("hologram", {})),
			"rot": int(s.get("rot", 0)),
		})
	return senarai

func _factory_snapshot_plan() -> Array:
	var senarai: Array = []
	for p in _plan_factory:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		senarai.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	return senarai
