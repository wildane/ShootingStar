extends "res://server/server_storage.gd"

## Modul smelter base server: state, simpan/muat, tick dan aksi smelter base.

const FAIL_SMELTER := "user://smelter_base.json"
# Smelter neutral hanya ada resipi Steel (0), Water + Oxygen (1) dan Oxyfuel (2).
const SMELTER_NEUTRAL_RESIPI: Array = [0, 1, 2]
# Smelter base dikongsi: keadaan milik server. _smelter = {ada, resipi, kuantiti,
# sedang, berhenti, baki, jumlah, unit_selesai, masa, hasil: Array}
var _smelter: Dictionary = {}
var _masa_smelter := 0.0
var _smelter_kotor := false
var _masa_smelter_lalu := 0.0

func _smelter_bersihkan() -> void:
	var r: int = _smelter_resipi_sah(int(_smelter.get("resipi", 0)))
	if not SMELTER_NEUTRAL_RESIPI.has(r):
		r = 0
	_smelter["resipi"] = r
	_smelter["kuantiti"] = clampi(int(_smelter.get("kuantiti", 1)), 1, 99)
	_smelter["sedang"] = bool(_smelter.get("sedang", false))
	_smelter["berhenti"] = bool(_smelter.get("berhenti", false))
	_smelter["baki"] = maxi(0, int(_smelter.get("baki", 0)))
	_smelter["jumlah"] = maxi(0, int(_smelter.get("jumlah", 0)))
	_smelter["unit_selesai"] = maxi(0, int(_smelter.get("unit_selesai", 0)))
	_smelter["masa"] = clampf(float(_smelter.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	var hasil: Array = []
	var mentah = _smelter.get("hasil", [])
	if typeof(mentah) == TYPE_ARRAY:
		for e in mentah:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var k := int(e.get("kuantiti", 0))
			if id == "" or id == "<null>" or k <= 0:
				continue
			var sedia := false
			for g in hasil:
				if str(g.get("id", "")) == id:
					g["kuantiti"] = int(g.get("kuantiti", 0)) + k
					sedia = true
					break
			if not sedia and hasil.size() < SAIZ_SLOT_SMELTER:
				hasil.append({"id": id, "nama": EquipAurora.nama_kanonik(id, str(e.get("nama", "Item"))), "ikon": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", "")), "kuantiti": k})
	_smelter["hasil"] = hasil
	if not bool(_smelter.get("sedang", false)):
		_smelter["baki"] = 0
		_smelter["jumlah"] = 0
		_smelter["unit_selesai"] = 0
		_smelter["masa"] = 0.0

func _muat_smelter() -> void:
	_smelter = _smelter_kosong()
	if FileAccess.file_exists(FAIL_SMELTER):
		var f := FileAccess.open(FAIL_SMELTER, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				for k in data.keys():
					_smelter[k] = data[k]
	_smelter_bersihkan()

func _simpan_smelter() -> void:
	var data := _smelter.duplicate(true)
	var f := FileAccess.open(FAIL_SMELTER, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _data_smelter() -> Dictionary:
	_smelter_bersihkan()
	var keadaan := _smelter.duplicate(true)
	# Kemajuan satu unit untuk bar/cincin klien: masa (0..3 saat) / MASA_LEBUR_SMELTER.
	var masa: float = clampf(float(keadaan.get("masa", 0.0)), 0.0, MASA_LEBUR_SMELTER)
	keadaan["progres"] = clampf(masa / MASA_LEBUR_SMELTER, 0.0, 1.0)
	return {"type": "smelter", "keadaan": keadaan}

func _hantar_smelter() -> void:
	var data := _data_smelter()
	# Simpan setiap perubahan bahan, progress dan output (termasuk tick 0.1 s).
	_simpan_smelter()
	_hantar_snapshot_semua(data)

func _hantar_smelter_kepada(id: int, penuh: bool = false) -> void:
	_hantar_snapshot_kepada(id, _data_smelter(), penuh)

## Posisi Smelter neutral/base (nod peta) untuk siaran bunyi siap MP.
func _pos_smelter_neutral() -> Vector2:
	if _dunia != null and is_instance_valid(_dunia):
		for n in _dunia.get_tree().get_nodes_in_group("Smelter"):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if bool(n.get_meta("server_spawned", false)):
				continue
			if str(n.get("nama_stesen")) == "Smelter":
				return (n as Node2D).global_position
	return Vector2.ZERO

func _tick_smelter(delta: float) -> void:
	if _klien.is_empty() or not bool(_smelter.get("sedang", false)):
		_masa_smelter_lalu = 0.0
		return
	var pos_siap: Array[Vector2] = []
	var resipi: Dictionary = SMELTER_RESIPI[_smelter_resipi_sah(int(_smelter.get("resipi", 0)))]
	_masa_smelter_lalu = float(_smelter.get("masa", 0.0)) + delta * MASA_LEBUR_SMELTER_KADAR
	while _masa_smelter_lalu >= MASA_LEBUR_SMELTER and bool(_smelter.get("sedang", false)):
		_masa_smelter_lalu -= MASA_LEBUR_SMELTER
		var siap := true
		for produk in resipi.get("keluaran", []):
			if not _masukkan_hasil_smelter(_smelter, produk):
				siap = false
				break
		if not siap:
			_masa_smelter_lalu = 0.0
			_smelter["sedang"] = false
			_smelter["berhenti"] = false
			_smelter["baki"] = 0
			_smelter["jumlah"] = 0
			_smelter["unit_selesai"] = 0
			_smelter["masa"] = 0.0
			_smelter_kotor = true
			break
		_smelter["baki"] = maxi(0, int(_smelter.get("baki", 0)) - 1)
		_smelter["unit_selesai"] = int(_smelter.get("unit_selesai", 0)) + 1
		# Satu bunyi siap bagi setiap unit (Smelter neutral/base).
		pos_siap.append(_pos_smelter_neutral())
		if int(_smelter["baki"]) > 0:
			if bool(_smelter.get("berhenti", false)):
				_smelter["baki"] = 0
			elif _mula_unit_smelter(_smelter):
				_smelter_kotor = true
				continue
			else:
				_smelter["baki"] = 0
		_smelter["sedang"] = false
		_smelter["berhenti"] = false
		_smelter["masa"] = 0.0
		_smelter["jumlah"] = 0
		_smelter["unit_selesai"] = 0
		_masa_smelter_lalu = 0.0
		_smelter_kotor = true
		break
	if bool(_smelter.get("sedang", false)):
		_smelter["masa"] = clampf(_masa_smelter_lalu, 0.0, MASA_LEBUR_SMELTER)
		_smelter_kotor = true
	else:
		_smelter["masa"] = 0.0
	for pos in pos_siap:
		siar_bunyi("dapat_item", pos, -4.0, 1.0, true)

func _smelter_aksi(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	if data.has("x") and data.has("y"):
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		var s: Dictionary = call("_smelter_pemain_cari", pos)
		if not s.is_empty():
			call("_smelter_pemain_aksi", id, data, pos, s, email)
			return
	_smelter_bersihkan()
	var aksi := str(data.get("aksi", ""))
	var resipi: int = _smelter_resipi_sah(int(data.get("resipi", _smelter.get("resipi", 0))))
	# Smelter neutral hanya ada resipi Steel, Water + Oxygen dan Oxyfuel.
	if not SMELTER_NEUTRAL_RESIPI.has(resipi):
		_hantar_smelter()
		return
	if aksi == "pilih_resipi" or aksi == "kuantiti":
		if not bool(_smelter.get("sedang", false)):
			if resipi != int(_smelter.get("resipi", 0)):
				_smelter["resipi"] = resipi
				_smelter["kuantiti"] = 1
			if aksi == "kuantiti":
				_smelter["kuantiti"] = clampi(int(data.get("kuantiti", _smelter.get("kuantiti", 1))), 1, 99)
			_smelter_kotor = true
		_hantar_smelter()
		return
	if aksi == "cancel":
		if bool(_smelter.get("sedang", false)) and not bool(_smelter.get("berhenti", false)):
			_smelter["berhenti"] = true
			_smelter_kotor = true
		_hantar_smelter()
		return
	if aksi == "ambil":
		var id_ambil := str(data.get("id", ""))
		var hasil: Array = _smelter.get("hasil", [])
		for i in hasil.size():
			var e = hasil[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_ambil:
				continue
			var banyak := int(e.get("kuantiti", 0))
			hasil.remove_at(i)
			_smelter["hasil"] = hasil
			if banyak > 0:
				_inventori_tambah(email, {"id": id_ambil, "nama": str(e.get("nama", "Item")), "ikon_path": str(e.get("ikon", "")), "scene_path": str(e.get("scene_path", ""))}, banyak)
				_hantar_inventori(id)
			_smelter_kotor = true
			_hantar_smelter()
			return
		_hantar_smelter_kepada(id)
		return
	if aksi == "craft":
		if bool(_smelter.get("sedang", false)):
			return
		if resipi != int(_smelter.get("resipi", 0)):
			_smelter["resipi"] = resipi
			_smelter["kuantiti"] = 1
		var minta: int = clampi(int(data.get("kuantiti", _smelter.get("kuantiti", 1))), 1, 99)
		_smelter["kuantiti"] = minta
		var r: Dictionary = SMELTER_RESIPI[resipi]
		# Kira bahan dalam kotak output dahulu, kemudian tambah beg pemain.
		var unit_kotak := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_kotak = mini(unit_kotak, int(floor(float(_bilangan_jumlah(_smelter, str(b.get("id", "")))) / float(perlu))))
		unit_kotak = maxi(0, unit_kotak)
		var unit_beg := 99
		for b in r.get("bahan", []):
			var perlu := maxi(1, int(b.get("kuantiti", 1)))
			unit_beg = mini(unit_beg, int(floor(float(_stok_inventori(email, str(b.get("id", "")))) / float(perlu))))
		unit_beg = maxi(0, unit_beg)
		var dapat: int = _maks_unit_ruang(_smelter, r, mini(minta, unit_kotak + unit_beg))
		if dapat <= 0:
			_hantar_smelter()
			return
		# Guna bahan yang sudah ada dalam kotak dahulu; tarik baki dari beg.
		var perlu_beg: int = maxi(0, dapat - unit_kotak)
		var semua_cukup := true
		for b in r.get("bahan", []):
			if _stok_inventori(email, str(b.get("id", ""))) < int(b.get("kuantiti", 1)) * perlu_beg:
				semua_cukup = false
				break
		if not semua_cukup:
			_hantar_inventori(id)
			_hantar_smelter()
			return
		var ditolak: Array = []
		var perlu_jenis := 0
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			perlu_jenis += 1
			if _tolak_bahan_inventori(email, id_b, jum):
				ditolak.append({"id": id_b, "jum": jum})
		# Kalau ada bahan gagal ditolak (jarang), pulangkan semua yang ditolak.
		if ditolak.size() < perlu_jenis:
			for b in r.get("bahan", []):
				var id_b := str(b.get("id", ""))
				if id_b == "":
					continue
				# Pulangkan jumlah penuh yang sudah ditolak (nama asal resipi).
				for d in ditolak:
					if str(d["id"]) == id_b and int(d["jum"]) > 0:
						_inventori_tambah(email, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon_path": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", ""))}, int(d["jum"]))
			_hantar_inventori(id)
			_hantar_smelter()
			return
		for b in r.get("bahan", []):
			var id_b := str(b.get("id", ""))
			var jum := int(b.get("kuantiti", 1)) * perlu_beg
			if jum <= 0:
				continue
			_masukkan_hasil_smelter(_smelter, {"id": id_b, "nama": str(b.get("nama", "Item")), "ikon": str(b.get("ikon", "")), "scene_path": str(b.get("scene_path", "")), "kuantiti": jum})
		_smelter["jumlah"] = dapat
		_smelter["baki"] = dapat
		_smelter["unit_selesai"] = 0
		_smelter_kotor = true
		var keluaran_skill: Array = r.get("keluaran", [])
		var id_keluar_skill := str(keluaran_skill[0].get("id", "")) if not keluaran_skill.is_empty() and typeof(keluaran_skill[0]) == TYPE_DICTIONARY else ""
		_skill_catat_klien(id, "smelt", dapat, "iron_ingot" if id_keluar_skill == "item_0009" else "")
		_masa_smelter_lalu = 0.0
		if not _mula_unit_smelter(_smelter):
			_smelter["baki"] = 0
			_smelter["jumlah"] = 0
			_smelter["sedang"] = false
		_hantar_inventori(id)
		_hantar_smelter()
		return
	_hantar_smelter_kepada(id)
