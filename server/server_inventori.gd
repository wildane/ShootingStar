extends "res://server/server_teras.gd"

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
## Throttle tick spoil MP sama seperti InventoryManager SP (0.25 s).
var _masa_tick_tamat_makanan := 0

## Modul inventori server: simpan/muat ikut email, tambah, buang dan pindah item.
## Nilai rasmi milik server; klien hanya hantar tindakan.

func _inventori_bilangan(email: String, id_item: String) -> int:
	var total := 0
	for e in _konteks_inventori_email(email):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			total += int(e.get("kuantiti", 0))
	return total

func _konteks_inventori_email(email: String) -> Array:
	if _inventori_klien.has(email) and typeof(_inventori_klien[email]) == TYPE_ARRAY:
		return (_inventori_klien[email] as Array).duplicate(true)
	return []

## Server tambah item ke inventori pemilik email (hanya dari drop yang lulus).
func _inventori_tambah(email: String, item: Dictionary, jumlah: int = 1) -> void:
	if jumlah <= 0:
		return
	var senarai: Array = _konteks_inventori_email(email)
	var id_item := str(item.get("id", ""))
	if id_item == "" or id_item == "<null>":
		return
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			e["kuantiti"] = int(e.get("kuantiti", 1)) + jumlah
			StatusPemainRef.tambah_tamat(e, jumlah, item.get("masa_tamat", []))
			if str(item.get("nama", "")) != "" and str(item.get("nama", "")) != id_item:
				e["nama"] = str(item.get("nama", ""))
			if str(item.get("ikon_path", "")) != "" and str(e.get("ikon_path", "")) == "":
				e["ikon_path"] = str(item.get("ikon_path", ""))
			if str(item.get("scene_path", "")) != "" and str(e.get("scene_path", "")) == "":
				e["scene_path"] = str(item.get("scene_path", ""))
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			return
	var entri_baru := {
		"id": id_item,
		"nama": str(item.get("nama", "Item")),
		"ikon_path": str(item.get("ikon_path", "")),
		"scene_path": str(item.get("scene_path", "")),
		"kuantiti": jumlah,
	}
	if StatusPemainRef.adalah_makanan_bertimer(id_item):
		StatusPemainRef.tambah_tamat(entri_baru, jumlah, item.get("masa_tamat", []))
	senarai.append(entri_baru)
	_inventori_klien[email] = senarai
	_inventori_kotor = true
	_simpan_inventori()

## Hantar inventori semasa (server-authoritative) kepada klien pemilik.
func _hantar_inventori(id: int) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	_hantar(id, {"type": "inventori", "items": _konteks_inventori_email(email)})

## Klien minta buang item (cth buang 1). Server semak stok dahulu.
func _inventori_buang(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	if id_item == "" or jumlah <= 0:
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	for i in senarai.size():
		var e = senarai[i]
		if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
			continue
		var ada := int(e.get("kuantiti", 0))
		if ada < jumlah:
			_hantar_inventori(id)
			return
		e["kuantiti"] = ada - jumlah
		StatusPemainRef.potong_tamat(e, jumlah)
		if int(e["kuantiti"]) <= 0:
			senarai.remove_at(i)
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		_hantar_inventori(id)
		return
	_hantar_inventori(id)

## Klien minta pindah item antara beg dan kapal: {id, jumlah, arah}.
## Arah "ke_kapal" tolak dari beg jika stok cukup. Arah "ke_beg" hanya jika
## ada sumber stok di kapal; klien tidak hantar inventori kapal penuh, jadi
## server tolak (dan hantar inventori semula) jika tiada bukti stok.
## Tick timer makanan server: tukar 1 makanan tamat kepada 1 Spoiled Food dalam
## inventori pemain. Semua klien nampak inventori yang sama (server hantar).
func _tick_tamat_makanan(sekarang: float = -1.0) -> int:
	if sekarang < 0.0:
		var ms := Time.get_ticks_msec()
		if ms - _masa_tick_tamat_makanan < 250:
			return 0
		_masa_tick_tamat_makanan = ms
	var t: float = sekarang if sekarang >= 0.0 else Time.get_unix_time_from_system()
	var jumlah_basi: int = 0
	for email in _inventori_klien.keys():
		var mentah = _inventori_klien[email]
		if typeof(mentah) != TYPE_ARRAY:
			continue
		var senarai: Array = mentah
		var rosak: int = StatusPemainRef.proses_tamat_senarai(senarai, t)
		if rosak <= 0:
			continue
		jumlah_basi += rosak
		var jumpa := false
		for e in senarai:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == StatusPemainRef.ID_MAKANAN_BASI:
				e["kuantiti"] = int(e.get("kuantiti", 0)) + rosak
				jumpa = true
				break
		if not jumpa:
			senarai.append({
				"id": StatusPemainRef.ID_MAKANAN_BASI,
				"nama": StatusPemainRef.NAMA_MAKANAN_BASI,
				"ikon_path": StatusPemainRef.IKON_MAKANAN_BASI,
				"scene_path": StatusPemainRef.SCENE_MAKANAN_BASI,
				"kuantiti": rosak,
			})
		_inventori_klien[email] = senarai
		_inventori_kotor = true
		_simpan_inventori()
		for id_klien in _klien.keys():
			if _klien.has(id_klien) and _email_klien(int(id_klien)) == str(email) \
					and bool(_klien[id_klien].get("siap", false)):
				_hantar_inventori(int(id_klien))
	return jumlah_basi

func _inventori_pindah(id: int, data: Dictionary) -> void:
	var email := _email_klien(id)
	if email == "":
		return
	var id_item := str(data.get("id", ""))
	var jumlah := int(data.get("jumlah", 1))
	var arah := str(data.get("arah", ""))
	if id_item == "" or jumlah <= 0 or not (arah == "ke_kapal" or arah == "ke_beg"):
		_hantar_inventori(id)
		return
	var senarai: Array = _konteks_inventori_email(email)
	if arah == "ke_kapal":
		for i in senarai.size():
			var e = senarai[i]
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != id_item:
				continue
			var ada := int(e.get("kuantiti", 0))
			if ada < jumlah:
				_hantar_inventori(id)
				return
			e["kuantiti"] = ada - jumlah
			if int(e["kuantiti"]) <= 0:
				senarai.remove_at(i)
			_inventori_klien[email] = senarai
			_inventori_kotor = true
			_simpan_inventori()
			_hantar_inventori(id)
			return
	# ke_beg (atau tiada stok): tolak dan pulangkan inventori baharu.
	_hantar_inventori(id)

## Simpan inventori ke fail (ikut email).
func _simpan_inventori() -> void:
	_inventori_kotor = false
	var data := {}
	for email in _inventori_klien.keys():
		data[email] = _inventori_klien[email]
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _muat_inventori() -> void:
	_inventori_klien.clear()
	var ada_timer_dibersihkan := false
	if not FileAccess.file_exists(FAIL_INVENTORI):
		return
	var f := FileAccess.open(FAIL_INVENTORI, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for kunci in data.keys():
		var email := str(kunci)
		var v = data[kunci]
		if not SkripNetwork.email_sah(email) or typeof(v) != TYPE_ARRAY:
			continue
		var senarai: Array = []
		for e in v:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id_item := str(e.get("id", ""))
			var kuantiti := int(e.get("kuantiti", 0))
			if id_item == "" or id_item == "<null>" or kuantiti <= 0:
				continue
			var entri_muat := {
				"id": id_item,
				"nama": str(e.get("nama", "Item")),
				"ikon_path": str(e.get("ikon_path", "")),
				"scene_path": str(e.get("scene_path", "")),
				"kuantiti": kuantiti,
			}
			if StatusPemainRef.adalah_makanan_bertimer(id_item):
				var cek_timer: Dictionary = e.duplicate()
				cek_timer["kuantiti"] = kuantiti
				if StatusPemainRef.bersihkan_tamat_berlebih(cek_timer):
					ada_timer_dibersihkan = true
				StatusPemainRef.tambah_tamat(entri_muat, kuantiti, cek_timer.get("masa_tamat", []))
			senarai.append(entri_muat)
		_inventori_klien[email] = senarai
	if ada_timer_dibersihkan:
		_simpan_inventori()
	print("[Server] %d inventori pemain dimuatkan" % _inventori_klien.size())
