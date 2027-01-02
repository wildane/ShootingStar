extends "res://server/server_kitchen.gd"

## Modul meja penyelidikan server (Part 7): state penyelidikan dikongsi,
## plan/bina/baiki/roboh meja, dan tindakan buka/mula/bayar penyelidikan.
## Klien hanya hantar input; server sahkan bahan, potong inventori pemain,
## jalankan masa dan tentukan hasil. State disimpan dalam research_state.json.

const ResearchDataRef := preload("res://scene/level_3/build_system/research_table/ResearchData.gd")
const ResearchActualRef := preload("res://scene/level_3/build_system/research_table/ResearchTable_Actual.gd")
const BeeHiveActualRef := preload("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.gd")
const FAIL_RESEARCH := "user://research_state.json"
const FAIL_RESEARCH_PLAN := "user://research_plan_state.json"
const FAIL_RESEARCH_STORAGE := "user://research_storage_state.json"
const FAIL_BEE_HIVE := "user://bee_hive_state.json"
const FAIL_BEE_HIVE_PLAN := "user://bee_hive_plan_state.json"
const BEE_HIVE_SCENE := "res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn"
const RESEARCH_SCENE := "res://scene/level_3/build_system/research_table/ResearchTable_Actual.tscn"
const JARAK_MEJA := 8.0
const JARAK_AKSI := 200.0
const SELANG_SIAR_RESEARCH := 0.2
const SELANG_SIMPAN_RESEARCH := 1.0

var _research_meja: Array = [] # Array of {x, y, hp}
var _plan_research: Array = [] # Array of {x, y}
var _research: Dictionary = {}
var _masa_research_siar := 0.0
var _masa_research_simpan := 0.0
## Fasa 2A: state Storage Access per rangkaian PowerGrid (server-authoritative).
var _research_storage: Dictionary = {}
var _masa_research_storage_siar := 0.0
var _masa_research_storage_simpan := 0.0
## Bee Hive MP: rekod {x, y, rot, pemilik} dan plan {x, y, rot}.
var _bee_hive: Array = []
var _plan_bee_hive: Array = []

# ----------------------------------------------------------
# Cari / state
# ----------------------------------------------------------
func _research_meja_nod(pos: Vector2) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		if (n as Node2D).global_position.distance_to(pos) <= JARAK_MEJA:
			return n as Node2D
	return null

func _research_meja_keadaan(pos: Vector2) -> Dictionary:
	for s in _research_meja:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= JARAK_MEJA:
			return s
	return {}

func _research_payload() -> Dictionary:
	var data := ResearchDataRef.maklum_balas(_research)
	data["type"] = "kesan"
	data["kesan"] = "research_state"
	return data

func _hantar_research_state_kepada(id: int) -> void:
	_hantar(id, _research_payload())

func _siar_research_state() -> void:
	var data := _research_payload()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), data)

func _research_ralat(id: int, mesej: String) -> void:
	_hantar(id, {"type": "kesan", "kesan": "research_ralat", "mesej": mesej})
	_hantar_research_state_kepada(id)

func _research_meja_bersih(mentah) -> Array:
	var hasil: Array = []
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	for e in mentah:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := maxi(1, int(e.get("hp", RepairStrukturRef.HP_LALAI)))
		hasil.append({"x": pos.x, "y": pos.y, "hp": hp_val, "rot": int(e.get("rot", 0))})
	return hasil

# ----------------------------------------------------------
# Muat / simpan
# ----------------------------------------------------------
func _muat_research() -> void:
	_research_meja.clear()
	_research = ResearchDataRef.default_state()
	if FileAccess.file_exists(FAIL_RESEARCH):
		var f := FileAccess.open(FAIL_RESEARCH, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				_research_meja = _research_meja_bersih(data.get("meja", []))
				_research = ResearchDataRef.bersih_state(data.get("penyelidikan", {}))
			elif typeof(data) == TYPE_ARRAY:
				_research_meja = _research_meja_bersih(data)
	_research = ResearchDataRef.bersih_state(_research)
	_research_meja = _research_meja_bersih(_research_meja)
	_muat_research_storage()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var scene := load(RESEARCH_SCENE) as PackedScene
	for e in _research_meja:
		if scene == null or induk == null:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var hp_val := maxi(1, int(e.get("hp", RepairStrukturRef.HP_LALAI)))
		var rot_val := int(e.get("rot", 0))
		var meja := scene.instantiate() as Node2D
		induk.add_child(meja)
		meja.global_position = pos
		meja.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(meja)
		meja.set_meta("server_spawned", true)
		var hpmax := RepairStrukturRef.hp_maks(meja)
		if hpmax < 1:
			hpmax = RepairStrukturRef.HP_LALAI
		if hp_val > hpmax:
			hpmax = hp_val
		meja.set_meta(RepairStrukturRef.KUNCI_HP, hp_val)
		meja.set_meta(RepairStrukturRef.KUNCI_MAKS, hpmax)
	print("[Server] %d meja penyelidikan dimuatkan, %d projek selesai" % [_research_meja.size(), (_research.get("selesai", []) as Array).size()])

func _simpan_research() -> void:
	_simpan_research_storage()
	if _dunia == null or not is_instance_valid(_dunia):
		return
	# Kemas kini HP meja daripada nod yang masih hidup.
	for n in _dunia.get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(n) or not (n is Node2D):
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if n.is_queued_for_deletion():
			continue
		var hp_val := int(n.get_meta(RepairStrukturRef.KUNCI_HP, RepairStrukturRef.HP_LALAI))
		for s in _research_meja:
			if typeof(s) != TYPE_DICTIONARY:
				continue
			if Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to((n as Node2D).global_position) <= JARAK_MEJA:
				s["hp"] = hp_val
	for s in _research_meja:
		if typeof(s) == TYPE_DICTIONARY:
			s["hp"] = maxi(1, int(s.get("hp", RepairStrukturRef.HP_LALAI)))
	_research = ResearchDataRef.bersih_state(_research)
	var f := FileAccess.open(FAIL_RESEARCH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"meja": _research_meja,
		"penyelidikan": _research,
	}))
	f.close()

func _muat_research_plan() -> void:
	_plan_research.clear()
	if not FileAccess.file_exists(FAIL_RESEARCH_PLAN):
		return
	var f := FileAccess.open(FAIL_RESEARCH_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		_plan_research.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0))})

func _simpan_research_plan() -> void:
	var f := FileAccess.open(FAIL_RESEARCH_PLAN, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_plan_research))
	f.close()

# ----------------------------------------------------------
# Tindakan klien: buka / mula / bayar / sync
# ----------------------------------------------------------
func _research_buka(id: int, data: Dictionary) -> void:
	var id_projek := str(data.get("id", data.get("projek", "")))
	_research = ResearchDataRef.bersih_state(_research)
	if id_projek == "":
		_hantar_research_state_kepada(id)
		return
	if not ResearchDataRef.id_sah(id_projek):
		_research_ralat(id, "penyelidikan tidak wujud")
		return
	if not ResearchDataRef.boleh_dibuka(id_projek, _research):
		_research_ralat(id, "penyelidikan dikunci")
		return
	if not (_research["dibuka"] as Array).has(id_projek):
		_research["dibuka"].append(id_projek)
	_research["pilih"] = id_projek
	_simpan_research()
	_siar_research_state()

func _research_mula_bayar(id: int, data: Dictionary, aksi: String) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_projek := str(data.get("id", data.get("projek", "")))
	_research = ResearchDataRef.bersih_state(_research)
	if not ResearchDataRef.id_sah(id_projek):
		_research_ralat(id, "penyelidikan tidak wujud")
		return
	if (_research["selesai"] as Array).has(id_projek):
		_research_ralat(id, "penyelidikan sudah selesai")
		return
	if str(_research["aktif"]) != "":
		_research_ralat(id, "sedang menyelidik")
		return
	if not ResearchDataRef.boleh_dibuka(id_projek, _research):
		_research_ralat(id, "penyelidikan dikunci")
		return
	var def := ResearchDataRef.cari(id_projek)
	var kos := ResearchDataRef.kos_definisi(def)
	# Semak semua bahan dahulu; jangan potong separuh jalan.
	for b in kos:
		if _inventori_bilangan(email, str(b.get("id", ""))) < int(b.get("jumlah", 0)):
			_research_ralat(id, "bahan tak cukup: " + str(b.get("nama", b.get("id", ""))))
			return
	var dibayar: Array = []
	for b in kos:
		var id_item := str(b.get("id", ""))
		var jumlah := int(b.get("jumlah", 0))
		if _tolak_bahan_inventori(email, id_item, jumlah):
			dibayar.append({"id": id_item, "nama": str(b.get("nama", "")), "jumlah": jumlah})
		else:
			for balik in dibayar:
				_inventori_tambah(email, {"id": str(balik.get("id", "")), "nama": str(balik.get("nama", ""))}, int(balik.get("jumlah", 0)))
			_hantar_inventori(id)
			_research_ralat(id, "bahan tak cukup")
			return
	if not (_research["dibuka"] as Array).has(id_projek):
		_research["dibuka"].append(id_projek)
	_research["aktif"] = id_projek
	_research["masa"] = 0.0
	_research["pilih"] = id_projek
	_research["dibayar"][id_projek] = {"kos": dibayar, "oleh": email}
	_masa_research_siar = 0.0
	_masa_research_simpan = 0.0
	_simpan_research()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {
				"type": "kesan", "kesan": "research_mula",
				"id": id_projek, "oleh": email, "aksi": aksi,
			})
	_siar_research_state()
	print("[Server] Research %s dimulakan oleh %s" % [id_projek, email])

func _research_aksi(id: int, data: Dictionary) -> void:
	var aksi := str(data.get("aksi", "")).to_lower()
	if aksi == "sync" or aksi == "minta":
		_hantar_research_state_kepada(id)
		return
	_research = ResearchDataRef.bersih_state(_research)
	if aksi == "buka" or aksi == "pilih":
		_research_buka(id, data)
		return
	if aksi == "mula" or aksi == "bayar":
		_research_mula_bayar(id, data, aksi)
		return
	_hantar_research_state_kepada(id)

func _tick_research(delta: float) -> void:
	_tick_research_storage(delta)
	if _research.is_empty():
		return
	var aktif := str(_research.get("aktif", ""))
	if aktif == "":
		return
	var def := ResearchDataRef.cari(aktif)
	if def.is_empty():
		_research = ResearchDataRef.bersih_state(_research)
		_simpan_research()
		_siar_research_state()
		return
	var masa_maks := maxf(0.01, float(def.get("masa", 1.0)))
	_research["masa"] = clampf(float(_research.get("masa", 0.0)) + delta, 0.0, masa_maks)
	_masa_research_siar += delta
	_masa_research_simpan += delta
	if _masa_research_simpan >= SELANG_SIMPAN_RESEARCH:
		_masa_research_simpan = 0.0
		_simpan_research()
	if float(_research["masa"]) >= masa_maks - 0.0001:
		_research["aktif"] = ""
		_research["masa"] = 0.0
		if not (_research["selesai"] as Array).has(aktif):
			_research["selesai"].append(aktif)
		_research = ResearchDataRef.bersih_state(_research)
		_simpan_research()
		_masa_research_siar = 0.0
		_siar_research_state()
		for cid in _klien.keys():
			if _klien[cid].get("siap", false):
				_hantar(int(cid), {
					"type": "kesan", "kesan": "research_selesai",
					"id": aktif,
					"nama": str(def.get("nama", aktif)),
					"hasil": (def.get("hasil", {}) as Dictionary).duplicate(true),
				})
		var pos_bunyi := Vector2.ZERO
		if not _research_meja.is_empty() and typeof(_research_meja[0]) == TYPE_DICTIONARY:
			pos_bunyi = Vector2(float(_research_meja[0].get("x", 0.0)), float(_research_meja[0].get("y", 0.0)))
		Sfx.mainkan_di("bina_siap", pos_bunyi, -6.0)
		print("[Server] Research %s selesai" % aktif)
		return
	if _masa_research_siar >= SELANG_SIAR_RESEARCH:
		_masa_research_siar = 0.0
		_siar_research_state()

# ----------------------------------------------------------
# Plan / bina / baiki / roboh / hancur meja
# ----------------------------------------------------------
func _research_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	for p in _plan_research:
		if typeof(p) == TYPE_DICTIONARY and Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_MEJA:
			return
	_plan_research.append({"x": pos.x, "y": pos.y})
	_simpan_research_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "research_plan", "x": pos.x, "y": pos.y})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _research_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_research.size():
		if Vector2(float(_plan_research[i]["x"]), float(_plan_research[i]["y"])).distance_to(pos) <= JARAK_MEJA:
			_plan_research.remove_at(i)
		else:
			i += 1
	_simpan_research_plan()
	for kid in _klien.keys():
		_hantar(int(kid), {"type": "kesan", "kesan": "research_plan_hapus", "x": pos.x, "y": pos.y})

func _research_bina(id: int, data: Dictionary) -> void:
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
		if ppos.distance_to(pos) > JARAK_AKSI:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var ada_plan := false
	for p in _plan_research:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_MEJA:
			ada_plan = true
			break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"})
		return
	for s in _research_meja:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0))).distance_to(pos) <= JARAK_MEJA:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"})
			return
	var kos: Array = ResearchDataRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])})
			return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id)
			return
	var scene := load(RESEARCH_SCENE) as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id)
		return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var meja := scene.instantiate() as Node2D
	induk.add_child(meja)
	meja.global_position = pos
	meja.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(meja)
	meja.set_meta("server_spawned", true)
	var hp_maks := RepairStrukturRef.hp_maks(meja)
	if hp_maks < 1:
		hp_maks = RepairStrukturRef.HP_LALAI
	meja.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	meja.set_meta(RepairStrukturRef.KUNCI_MAKS, hp_maks)
	var i := 0
	while i < _plan_research.size():
		if Vector2(float(_plan_research[i]["x"]), float(_plan_research[i]["y"])).distance_to(pos) <= JARAK_MEJA:
			_plan_research.remove_at(i)
		else:
			i += 1
	_simpan_research_plan()
	_research_meja.append({"x": pos.x, "y": pos.y, "hp": hp_maks, "rot": rotasi})
	_simpan_research()
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "research_bina", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "research_plan_hapus", "x": pos.x, "y": pos.y, "rot": rotasi})
			_hantar(cid, _research_payload())
	print("[Server] Meja penyelidikan dibina di ", pos)

func _research_repair(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var meja := _research_meja_nod(pos)
	if meja == null:
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(meja.global_position) > JARAK_AKSI:
			return
	if not RepairStrukturRef.rosak(meja):
		return
	var kos: Array = RepairStrukturRef.kos_repair(meja, _faktor_repair_struktur_email(email))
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
	var hp_maks := RepairStrukturRef.hp_maks(meja)
	meja.set_meta(RepairStrukturRef.KUNCI_HP, hp_maks)
	for s in _research_meja:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_MEJA:
			s["hp"] = hp_maks
	_simpan_research()
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "research_hp", "x": pos.x, "y": pos.y, "hp": hp_maks, "hp_maks": hp_maks})

func _research_set_hp(pos: Vector2, hp: int) -> void:
	var meja := _research_meja_nod(pos)
	var hp_maks := RepairStrukturRef.HP_LALAI
	if meja != null:
		meja.set_meta(RepairStrukturRef.KUNCI_HP, hp)
		hp_maks = RepairStrukturRef.hp_maks(meja)
	else:
		for s in _research_meja:
			if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_MEJA:
				hp_maks = maxi(1, int(s.get("hp", RepairStrukturRef.HP_LALAI)))
				break
	for s in _research_meja:
		if typeof(s) == TYPE_DICTIONARY and Vector2(float(s["x"]), float(s["y"])).distance_to(pos) <= JARAK_MEJA:
			s["hp"] = hp
	_simpan_research()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "research_hp", "x": pos.x, "y": pos.y, "hp": hp, "hp_maks": hp_maks})

func _research_hapus_state(pos: Vector2) -> void:
	var i := 0
	while i < _research_meja.size():
		if typeof(_research_meja[i]) == TYPE_DICTIONARY and Vector2(float(_research_meja[i]["x"]), float(_research_meja[i]["y"])).distance_to(pos) <= JARAK_MEJA:
			_research_meja.remove_at(i)
		else:
			i += 1
	_simpan_research()

func _research_hancur_server(pos: Vector2) -> void:
	var meja := _research_meja_nod(pos)
	if meja != null:
		PowerGrid.nyahdaftar_perabot(meja)
		if not meja.is_queued_for_deletion():
			meja.queue_free()
	_research_hapus_state(pos)
	PowerGrid.tanda_kotor_semua("research_hancur")
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "research_hapus", "x": pos.x, "y": pos.y, "rosak": true})
	_hantar_power()
	print("[Server] Meja penyelidikan musnah di ", pos)

func _research_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var meja := _research_meja_nod(pos)
	if meja == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"})
		return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(meja.global_position) > JARAK_AKSI:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"})
			return
	var damaged := RepairStrukturRef.rosak(meja)
	if not damaged:
		var kos: Array = ResearchDataRef.kos_bina_data()
		for bahan in kos:
			_inventori_tambah(email, {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}, int(bahan.get("jumlah", 0)))
	var spos := meja.global_position
	PowerGrid.nyahdaftar_perabot(meja)
	if not meja.is_queued_for_deletion():
		meja.queue_free()
	_research_hapus_state(spos)
	PowerGrid.tanda_kotor_semua("research_roboh")
	_hantar_inventori(id)
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "research_hapus", "x": spos.x, "y": spos.y, "rosak": damaged})
	_hantar_power()

# ----------------------------------------------------------
# State untuk snapshot
# ----------------------------------------------------------
func _research_snapshot_meja() -> Array:
	var senarai: Array = []
	for s in _research_meja:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
		var hp_val := int(s.get("hp", RepairStrukturRef.HP_LALAI))
		var meja := _research_meja_nod(pos)
		var hp_maks := RepairStrukturRef.hp_maks(meja) if meja != null else maxi(RepairStrukturRef.HP_LALAI, hp_val)
		senarai.append({
			"x": pos.x,
			"y": pos.y,
			"hp": hp_val,
			"hp_maks": hp_maks,
			"rot": int(s.get("rot", 0)),
		})
	return senarai

func _research_snapshot_plan() -> Array:
	var senarai: Array = []
	for p in _plan_research:
		if typeof(p) != TYPE_DICTIONARY:
			continue
		senarai.append({"x": float(p.get("x", 0.0)), "y": float(p.get("y", 0.0))})
	return senarai


# ----------------------------------------------------------
# Fasa 2A: Research Storage Access per rangkaian PowerGrid
# ----------------------------------------------------------
func _kemas_unlock_research_storage() -> void:
	var aktif := false
	for k in _research_storage.keys():
		if ResearchStorageRef.sudah_unlock(ResearchStorageRef.bersih_state(_research_storage[k])):
			aktif = true
			break
	_research_storage_unlock_aktif = aktif

func _muat_research_storage() -> void:
	_research_storage.clear()
	_research_storage_unlock_aktif = false
	if not FileAccess.file_exists(FAIL_RESEARCH_STORAGE):
		return
	var f := FileAccess.open(FAIL_RESEARCH_STORAGE, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in (data as Dictionary).keys():
		var kunci := str(k)
		if kunci == "":
			continue
		_research_storage[kunci] = ResearchStorageRef.pakai_data_simpan(data[k])
	_kemas_unlock_research_storage()
	print("[Server] %d state research storage dimuatkan" % _research_storage.size())

func _simpan_research_storage() -> void:
	var keluar: Dictionary = {}
	for k in _research_storage.keys():
		keluar[str(k)] = ResearchStorageRef.data_simpan(_research_storage[k])
	var f := FileAccess.open(FAIL_RESEARCH_STORAGE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(keluar))
	f.close()

func _research_storage_state(kunci: String) -> Dictionary:
	if not _research_storage.has(kunci):
		_research_storage[kunci] = ResearchStorageRef.state_baru()
	var s: Dictionary = ResearchStorageRef.bersih_state(_research_storage[kunci])
	_research_storage[kunci] = s
	return s

func _research_storage_payload() -> Array:
	var hasil: Array = []
	for k in _research_storage.keys():
		var st: Dictionary = ResearchStorageRef.bersih_state(_research_storage[k])
		var d: Dictionary = ResearchStorageRef.data_simpan(st)
		d["kunci"] = str(k)
		d["jenis"] = ResearchStorageRef.ID_UNLOCK
		d["nama"] = ResearchStorageRef.NAMA
		d["masa_saat"] = float(st.get("masa", 0.0))
		d["masa_maks"] = ResearchStorageRef.MASA
		d["berjalan"] = ResearchStorageRef.sedang_aktif(st)
		d["unlock"] = ResearchStorageRef.sudah_unlock(st)
		d["progres"] = ResearchStorageRef.progres(st)
		d["bahan"] = (st.get("bahan", []) as Array).duplicate(true)
		d["masa_mula"] = float(st.get("masa_mula", 0.0))
		d["stok"] = _research_storage_stok(str(k))
		hasil.append(d)
	return hasil

func _research_storage_ada_kuasa(kunci: String) -> bool:
	if _dunia == null or not is_instance_valid(_dunia):
		return false
	for n in _dunia.get_tree().get_nodes_in_group("ResearchTable"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if ResearchStorageRef.kunci_grid(n) != kunci:
			continue
		if bool(n.get("has_power")):
			return true
	return false

func _siar_research_storage() -> void:
	var data := {"type": "kesan", "kesan": "research_storage_state",
		"senarai": _research_storage_payload()}
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), data)

func _research_storage_ralat(id: int, mesej: String) -> void:
	_hantar(id, {"type": "kesan", "kesan": "research_storage_ralat", "mesej": mesej})
	_hantar(id, {"type": "kesan", "kesan": "research_storage_state",
		"senarai": _research_storage_payload()})

func _research_storage_minta(id: int) -> void:
	_hantar(id, {"type": "kesan", "kesan": "research_storage_state",
		"senarai": _research_storage_payload()})

func _research_storage_senarai_grid(kunci: String) -> Array:
	var hasil: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return hasil
	for n in _dunia.get_tree().get_nodes_in_group("Storage"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		if ResearchStorageRef.kunci_grid(n) != kunci:
			continue
		var st := _storage_cari((n as Node2D).global_position)
		if not st.is_empty():
			hasil.append(st)
	return hasil

func _research_storage_simpanan_grid(kunci: String) -> Array:
	var hasil: Array = []
	for st in _research_storage_senarai_grid(kunci):
		if typeof(st) == TYPE_DICTIONARY:
			var simpanan = st.get("simpanan", [])
			if typeof(simpanan) != TYPE_ARRAY:
				simpanan = []
				st["simpanan"] = simpanan
			hasil.append(simpanan)
	return hasil

func _research_storage_stok(kunci: String) -> Dictionary:
	return ResearchStorageRef.stok_storan(_research_storage_simpanan_grid(kunci))

func _research_storage_projek_unlock_aktif(projek: String) -> bool:
	for k in _research_storage.keys():
		var st: Dictionary = ResearchStorageRef.bersih_state(_research_storage[k])
		if ResearchStorageRef.sudah_unlock_projek(st, projek):
			return true
	return false

func _research_storage_mula(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var projek := str(data.get("projek", ResearchStorageRef.ID_UNLOCK))
	if not ResearchStorageRef.id_projek_sah(projek):
		_research_storage_ralat(id, "penyelidikan tidak wujud")
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var meja := _research_meja_nod(pos)
	if meja == null:
		_research_storage_ralat(id, "meja tidak dijumpai")
		return
	var kunci := ResearchStorageRef.kunci_grid(meja)
	if kunci == "":
		_research_storage_ralat(id, "rangkaian tidak dijumpai")
		return
	if projek == ResearchStorageRef.ID_UNLOCK and _research_storage_unlock_aktif:
		_research_storage_ralat(id, "research sudah selesai")
		return
	if projek != ResearchStorageRef.ID_UNLOCK and _research_storage_projek_unlock_aktif(projek):
		_research_storage_ralat(id, "research sudah selesai")
		return
	var st := _research_storage_state(kunci)
	if ResearchStorageRef.sudah_unlock_projek(st, projek):
		_research_storage_ralat(id, "research sudah selesai")
		return
	if ResearchStorageRef.ada_aktif(st):
		_research_storage_ralat(id, "research sedang berjalan")
		return
	if not bool(meja.get("has_power")):
		_research_storage_ralat(id, "NO GRID POWER")
		return
	var kos: Array = ResearchStorageRef.kos_bahan_projek(projek)
	var senarai_storan := _research_storage_senarai_grid(kunci)
	var simpanan_arrs: Array = []
	for st_s in senarai_storan:
		if typeof(st_s) == TYPE_DICTIONARY:
			var simpanan = st_s.get("simpanan", [])
			if typeof(simpanan) == TYPE_ARRAY:
				simpanan_arrs.append(simpanan)
	var inv_pemain: Array = _konteks_inventori_email(email)
	var kurang := ResearchStorageRef.kurang_bahan_mp(inv_pemain, simpanan_arrs, kos)
	if not kurang.is_empty():
		var senarai_kurang: Array = []
		for k in kurang:
			senarai_kurang.append("%s x%d" % [str(k.get("nama", k.get("id", ""))), int(k.get("kurang", 0))])
		_research_storage_ralat(id, "bahan tak cukup: " + ", ".join(senarai_kurang))
		return
	if not ResearchStorageRef.tolak_bahan_mp(inv_pemain, simpanan_arrs, kos):
		_research_storage_ralat(id, "bahan tak cukup")
		return
	var dibayar: Array = []
	for b in kos:
		dibayar.append({"id": str(b.get("id", "")), "nama": str(b.get("nama", "")), "jumlah": int(b.get("diperlukan", 0))})
	if not ResearchStorageRef.mula_projek(st, projek, dibayar, Time.get_unix_time_from_system()):
		_research_storage_ralat(id, "tidak boleh mula")
		return
	_research_storage[kunci] = st
	_kemas_unlock_research_storage()
	_masa_research_storage_siar = 0.0
	_masa_research_storage_simpan = 0.0
	_simpan_research_storage()
	_inventori_klien[email] = inv_pemain
	_inventori_kotor = true
	_simpan_inventori()
	_hantar_inventori(id)
	if not senarai_storan.is_empty():
		_simpan_storage()
		for st_s in senarai_storan:
			if typeof(st_s) == TYPE_DICTIONARY:
				_hantar_storage_state(Vector2(float(st_s.get("x", 0.0)), float(st_s.get("y", 0.0))))
	_siar_research_storage()
	for cid in _klien.keys():
		if _klien[cid].get("siap", false):
			_hantar(int(cid), {"type": "kesan", "kesan": "research_mula",
				"id": projek, "oleh": email, "aksi": "mula"})
	print("[Server] Research %s dimulakan oleh %s guna Storage (grid %s)" % [projek, email, kunci])

func _research_storage_aksi(id: int, data: Dictionary) -> void:
	var aksi := str(data.get("aksi", "")).to_lower()
	if aksi == "minta" or aksi == "sync":
		_research_storage_minta(id)
		return
	if aksi == "mula":
		_research_storage_mula(id, data)
		return
	_research_storage_minta(id)

func _tick_research_storage(delta: float) -> void:
	if _research_storage.is_empty():
		return
	var ada_siap := false
	for k in _research_storage.keys():
		var st: Dictionary = ResearchStorageRef.bersih_state(_research_storage[k])
		var ada_kuasa := _research_storage_ada_kuasa(str(k))
		var siap_projek: Array = []
		if ResearchStorageRef.sedang_aktif(st):
			if ResearchStorageRef.kemajukan(st, delta, ada_kuasa):
				siap_projek.append(ResearchStorageRef.ID_UNLOCK)
		for def in ResearchStorageRef.semua_projek():
			var pid := str(def.get("id", ""))
			if ResearchStorageRef.sedang_aktif_projek(st, pid):
				if ResearchStorageRef.kemajukan_projek(st, pid, delta, ada_kuasa):
					siap_projek.append(pid)
		_research_storage[k] = st
		for pid in siap_projek:
			ada_siap = true
			_simpan_research_storage()
			print("[Server] Research %s selesai (grid %s)" % [pid, str(k)])
	_kemas_unlock_research_storage()
	if ada_siap:
		_masa_research_storage_siar = 0.0
		_siar_research_storage()
	_masa_research_storage_siar += delta
	_masa_research_storage_simpan += delta
	if _masa_research_storage_simpan >= SELANG_SIMPAN_RESEARCH:
		_masa_research_storage_simpan = 0.0
		_simpan_research_storage()
	if _masa_research_storage_siar >= SELANG_SIAR_RESEARCH and not ada_siap:
		_masa_research_storage_siar = 0.0
		_siar_research_storage()


# ----------------------------------------------------------
# Bee Hive (MP): plan / bina / roboh melalui server.
# Kos bina guna BeeHiveActual.kos_bina_data() (sama dengan SP) dan
# unlock guna ResearchStorage (projek bee_hive).
# ----------------------------------------------------------

func _muat_bee_hive() -> void:
	_bee_hive.clear()
	if not FileAccess.file_exists(FAIL_BEE_HIVE):
		return
	var f := FileAccess.open(FAIL_BEE_HIVE, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	var induk: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		induk = _dunia.get_node_or_null("Y_Sort_Container")
		if induk == null:
			induk = _dunia
	var scene := load(BEE_HIVE_SCENE) as PackedScene
	for e in data:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0)))
		var rot_val := int(e.get("rot", 0))
		var pemilik := str(e.get("pemilik", ""))
		var tugs = e.get("tugasan", {})
		if typeof(tugs) != TYPE_DICTIONARY:
			tugs = {}
		_bee_hive.append({"x": pos.x, "y": pos.y, "rot": rot_val, "pemilik": pemilik, "tugasan": tugs})
		if scene == null or induk == null:
			continue
		var h := scene.instantiate() as Node2D
		h.set_meta("server_spawned", true)
		h.set_meta("pemilik", pemilik)
		induk.add_child(h)
		h.global_position = pos
		h.rotation = deg_to_rad(float(rot_val))
		JADUAL.sedia_actual(h)
		if h.has_method("pakai_data_simpanan_tambahan"):
			h.call("pakai_data_simpanan_tambahan", {"bee_hive_tugasan": tugs})
	print("[Server] %d Bee Hive dimuatkan" % _bee_hive.size())

func _simpan_bee_hive() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for n in _dunia.get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if not bool(n.get_meta("server_spawned", false)):
			continue
		var tugs: Dictionary = {}
		if n.has_method("get_data_simpanan_tambahan"):
			var tamb = n.call("get_data_simpanan_tambahan")
			if typeof(tamb) == TYPE_DICTIONARY and typeof(tamb.get("bee_hive_tugasan", {})) == TYPE_DICTIONARY:
				tugs = (tamb.get("bee_hive_tugasan", {}) as Dictionary).duplicate(true)
		senarai.append({
			"x": (n as Node2D).global_position.x,
			"y": (n as Node2D).global_position.y,
			"rot": JADUAL.rotasi_nod(n),
			"pemilik": str(n.get_meta("pemilik", "")),
			"tugasan": tugs,
		})
	_bee_hive = senarai
	var f := FileAccess.open(FAIL_BEE_HIVE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(senarai))
		f.close()

func _muat_bee_hive_plan() -> void:
	_plan_bee_hive.clear()
	if not FileAccess.file_exists(FAIL_BEE_HIVE_PLAN):
		return
	var f := FileAccess.open(FAIL_BEE_HIVE_PLAN, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_ARRAY:
		return
	for e in data:
		if typeof(e) == TYPE_DICTIONARY:
			_plan_bee_hive.append({"x": float(e.get("x", 0.0)), "y": float(e.get("y", 0.0)), "rot": int(e.get("rot", 0))})

func _simpan_bee_hive_plan() -> void:
	var f := FileAccess.open(FAIL_BEE_HIVE_PLAN, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_plan_bee_hive))
		f.close()

func _bee_hive_plan(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	for p in _plan_bee_hive:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_MEJA:
			return
	_plan_bee_hive.append({"x": pos.x, "y": pos.y, "rot": rotasi})
	_simpan_bee_hive_plan()
	for kid in _klien.keys():
		if bool(_klien[int(kid)].get("siap", false)):
			_hantar(int(kid), {"type": "kesan", "kesan": "bee_hive_plan", "x": pos.x, "y": pos.y, "rot": rotasi})
	siar_bunyi("rancang_ok", pos, -7.0, 1.0, true, id)

func _bee_hive_plan_hapus(id: int, data: Dictionary) -> void:
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var i := 0
	while i < _plan_bee_hive.size():
		if Vector2(float(_plan_bee_hive[i]["x"]), float(_plan_bee_hive[i]["y"])).distance_to(pos) <= JARAK_MEJA:
			_plan_bee_hive.remove_at(i)
		else:
			i += 1
	_simpan_bee_hive_plan()
	for kid in _klien.keys():
		if bool(_klien[int(kid)].get("siap", false)):
			_hantar(int(kid), {"type": "kesan", "kesan": "bee_hive_plan_hapus", "x": pos.x, "y": pos.y})

func _bee_hive_hantar_inventori_email(email: String) -> void:
	if email == "":
		return
	for kid in _klien.keys():
		var cid := int(kid)
		if bool(_klien[cid].get("siap", false)) and _email_klien(cid) == email:
			_hantar_inventori(cid)

func _bee_hive_bina(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"}); return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var rotasi := int(data.get("rot", 0))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"}); return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to(pos) > JARAK_AKSI:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"}); return
	if not _research_storage_projek_unlock_aktif(ResearchStorageRef.ID_BEE_HIVE):
		_hantar(id, {"type": "ralat", "mesej": "research bee_hive belum selesai"}); return
	var ada_plan := false
	for p in _plan_bee_hive:
		if Vector2(float(p["x"]), float(p["y"])).distance_to(pos) <= JARAK_MEJA:
			ada_plan = true; break
	if not ada_plan:
		_hantar(id, {"type": "ralat", "mesej": "plan tiada"}); return
	for n in _dunia.get_tree().get_nodes_in_group("BeeHive"):
		if is_instance_valid(n) and n is Node2D and not n.is_queued_for_deletion() \
				and (n as Node2D).global_position.distance_to(pos) <= JARAK_MEJA:
			_hantar(id, {"type": "ralat", "mesej": "tempat diduduki"}); return
	var kos: Array = BeeHiveActualRef.kos_bina_data()
	for d in kos:
		if _inventori_bilangan(email, str(d["id"])) < int(d["jumlah"]):
			_hantar(id, {"type": "ralat", "mesej": "bahan tak cukup: " + str(d["id"])}); return
	var ditolak: Array = []
	for d in kos:
		if _tolak_bahan_inventori(email, str(d["id"]), int(d["jumlah"])):
			ditolak.append(d)
		else:
			for balik in ditolak:
				_inventori_tambah(email, balik, int(balik["jumlah"]))
			_hantar_inventori(id); return
	var scene := load(BEE_HIVE_SCENE) as PackedScene
	if scene == null:
		for d in kos:
			_inventori_tambah(email, d, int(d["jumlah"]))
		_hantar_inventori(id); return
	var induk := _dunia.get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = _dunia
	var h := scene.instantiate() as Node2D
	h.set_meta("server_spawned", true)
	h.set_meta("pemilik", email)
	induk.add_child(h)
	h.global_position = pos
	h.rotation = deg_to_rad(float(rotasi))
	JADUAL.sedia_actual(h)
	var i := 0
	while i < _plan_bee_hive.size():
		if Vector2(float(_plan_bee_hive[i]["x"]), float(_plan_bee_hive[i]["y"])).distance_to(pos) <= JARAK_MEJA:
			_plan_bee_hive.remove_at(i)
		else:
			i += 1
	_simpan_bee_hive_plan()
	_bee_hive.append({"x": pos.x, "y": pos.y, "rot": rotasi, "pemilik": email, "tugasan": {}})
	_simpan_bee_hive()
	PowerGrid.tanda_kotor_semua("bee_hive_bina")
	_hantar_inventori(id)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "bee_hive_bina", "x": pos.x, "y": pos.y, "rot": rotasi})
			_hantar(cid, {"type": "kesan", "kesan": "bee_hive_plan_hapus", "x": pos.x, "y": pos.y})

func _bee_hive_demolish(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var h: Node = null
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("BeeHive"):
			if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
				continue
			if bool(n.get_meta("server_spawned", false)) and (n as Node2D).global_position.distance_to(pos) <= JARAK_MEJA:
				h = n; break
	if h == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"}); return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((h as Node2D).global_position) > JARAK_AKSI:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"}); return
	var damaged := RepairStrukturRef.rosak(h)
	var pemilik := str(h.get_meta("pemilik", email))
	if pemilik == "":
		pemilik = email
	if not damaged:
		for bahan in BeeHiveActualRef.kos_bina_data():
			_inventori_tambah(pemilik, {
				"id": str(bahan.get("id", "")),
				"nama": str(bahan.get("nama", "")),
				"ikon_path": str(bahan.get("ikon_path", "")),
				"scene_path": str(bahan.get("scene_path", "")),
			}, int(bahan.get("jumlah", 0)))
	PowerGrid.nyahdaftar_perabot(h)
	var hpos := (h as Node2D).global_position
	h.queue_free()
	var i := 0
	while i < _bee_hive.size():
		if typeof(_bee_hive[i]) == TYPE_DICTIONARY \
				and Vector2(float(_bee_hive[i]["x"]), float(_bee_hive[i]["y"])).distance_to(hpos) <= JARAK_MEJA:
			_bee_hive.remove_at(i)
		else:
			i += 1
	_simpan_bee_hive()
	PowerGrid.tanda_kotor_semua("bee_hive_demolish")
	_hantar_inventori(id)
	if pemilik != email:
		_bee_hive_hantar_inventori_email(pemilik)
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "bee_hive_hapus", "x": hpos.x, "y": hpos.y, "rosak": damaged})


func _bee_hive_tugas(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		_hantar(id, {"type": "ralat", "mesej": "email kosong"}); return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if _dunia == null or not is_instance_valid(_dunia):
		_hantar(id, {"type": "ralat", "mesej": "dunia tiada"}); return
	var h: Node = null
	for n in _dunia.get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(n) or not (n is Node2D) or n.is_queued_for_deletion():
			continue
		if bool(n.get_meta("server_spawned", false)) \
				and (n as Node2D).global_position.distance_to(pos) <= JARAK_MEJA:
			h = n; break
	if h == null:
		_hantar(id, {"type": "ralat", "mesej": "nod tiada"}); return
	if _klien.has(id):
		var ppos: Vector2 = _klien[id].get("pos", Vector2.ZERO)
		if ppos.distance_to((h as Node2D).global_position) > JARAK_AKSI:
			_hantar(id, {"type": "ralat", "mesej": "terlalu jauh"}); return
	var koloni := str(data.get("koloni", ""))
	var indeks := int(data.get("indeks", -1))
	var tugas := str(data.get("tugas", ""))
	var kunci := BeeHiveActualRef.kunci_koloni(koloni)
	if kunci == "":
		_hantar(id, {"type": "ralat", "mesej": "koloni tidak sah"}); return
	if not _research_storage_projek_unlock_aktif(kunci):
		_hantar(id, {"type": "ralat", "mesej": "pekerja koloni belum unlock"}); return
	if not h.has_method("set_tugasan_pekerja") or not bool(h.call("set_tugasan_pekerja", koloni, indeks, tugas)):
		_hantar(id, {"type": "ralat", "mesej": "tugasan tidak sah"}); return
	_simpan_bee_hive()
	var hpos := (h as Node2D).global_position
	for kid in _klien.keys():
		var cid := int(kid)
		if _klien[cid].get("siap", false):
			_hantar(cid, {"type": "kesan", "kesan": "bee_hive_tugas", "x": hpos.x, "y": hpos.y,
				"koloni": koloni, "indeks": indeks, "tugas": tugas})

