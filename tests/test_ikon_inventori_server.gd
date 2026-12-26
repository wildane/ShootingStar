extends Node2D

## Ujian headless: ikon inventori MP tidak hilang. Server mesti simpan ikon_path
## daripada medan "ikon" (sumber resipi/smelter) atau jadual id untuk data lama,
## dan semua titik salin (kapal, beg, storage, drop) mengekalkan ikon_path.

const STEEL_IKON := "res://scene/Item/0009Steel/Image_steel.png"
const ORE_IKON := "res://scene/Item/0001BasicIronOre/Image_959.png"
const ICE_IKON := "res://scene/Item/0002MeteoriteIce/Image_393.png"
const OXY_IKON := "res://scene/Item/0046Oxyfuel/Image_oxyfuel.png"
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _item(id: String, nama: String, ikon: String, ikon_path: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": ikon, "ikon_path": ikon_path,
		"scene_path": "", "kuantiti": q}

func _kumpul_ikon(simpanan: Array, id: String) -> String:
	for e in simpanan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return str(e.get("ikon_path", ""))
	return ""

func _jalan() -> void:
	await get_tree().process_frame
	var srv = load("res://server/server_sesi.gd").new()
	var email := "ikon@shootingstar.test"

	# 1) Helper: ikon_path diutamakan, kemudian "ikon" rentetan, kemudian id.
	_semak(str(srv.call("_laluan_ikon_item", _item("item_0009", "Steel", ICE_IKON, STEEL_IKON, 1))) == STEEL_IKON,
		"I1: ikon_path sedia ada diutamakan")
	_semak(str(srv.call("_laluan_ikon_item", _item("item_0002", "Meteorite Ice", ICE_IKON, "", 1))) == ICE_IKON,
		"I2: ikon_path kosong -> fallback medan ikon (sumber resipi/smelter)")
	_semak(str(srv.call("_laluan_ikon_item", _item("item_0001", "Basic Iron Ore", "", "", 1))) == ORE_IKON,
		"I3: data lama tanpa ikon -> fallback ikon ikut id")

	# 2) _inventori_tambah dengan "ikon" sahaja mengisi ikon_path.
	srv.set("_inventori_klien", {email: []})
	srv.call("_inventori_tambah", email, _item("item_0002", "Meteorite Ice", ICE_IKON, "", 1), 2)
	var inv: Array = srv.call("_konteks_inventori_email", email)
	_semak(_kumpul_ikon(inv, "item_0002") == ICE_IKON,
		"I4: inventori pemain simpan ikon_path daripada medan ikon")

	# 3) Kapal: tambah melalui "ikon", pindah ke pemain dan sebaliknya.
	srv.set("_klien", {7: {"email": email, "pos": Vector2.ZERO,
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	var kapal: Dictionary = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "pemilik": email, "x": 0.0, "y": 0.0,
		"penunggang": 7, "simpanan": [],
	}, 1)
	srv.set("_kapal", {1: kapal})
	srv.call("_kapal_simpan_tambah", kapal, _item("item_0002", "Meteorite Ice", ICE_IKON, "", 1), 1)
	_semak(_kumpul_ikon(kapal.get("simpanan", []), "item_0002") == ICE_IKON,
		"I5: simpanan kapal simpan ikon_path daripada medan ikon")
	kapal["simpanan"] = [_item("item_0009", "Steel", "", "", 1)]
	srv.set("_kapal", {1: kapal})
	srv.set("_inventori_klien", {email: []})
	srv.call("_kapal_pindah", 7, {"kapal": 1, "id": "item_0009", "jumlah": 1, "arah": "ke_beg"})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(_kumpul_ikon(inv, "item_0009") == STEEL_IKON,
		"I6: Ship->Player isi ikon_path walaupun sumber data lama kosong")

	# 4) Beg: normalisasi dan ambil ke pemain mengekalkan/mengisi ikon_path.
	var beg: Dictionary = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0,
		"simpanan": [_item("item_0002", "Meteorite Ice", ICE_IKON, "", 1)],
	}, 1)
	_semak(_kumpul_ikon(beg.get("simpanan", []), "item_0002") == ICE_IKON,
		"I7: beg normalisasi guna medan ikon")
	var beg_legacy: Dictionary = srv.call("_beg_norm", {
		"x": 0.0, "y": 0.0,
		"simpanan": [_item("item_0001", "Basic Iron Ore", "", "", 1)],
	}, 2)
	_semak(_kumpul_ikon(beg_legacy.get("simpanan", []), "item_0001") == ORE_IKON,
		"I8: beg data lama dibaiki ikut id")
	srv.set("_beg", {"1": beg_legacy})
	srv.set("_inventori_klien", {email: []})
	srv.call("_beg_ambil", 7, {"beg": 1, "id": "item_0001", "jumlah": 1})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(_kumpul_ikon(inv, "item_0001") == ORE_IKON,
		"I9: Bag->Player bawa ikon_path")

	# 5) Storage: simpan dari pemain dan ambil semula mengekalkan ikon_path.
	var st := {"x": 0.0, "y": 0.0, "hp": 10, "simpanan": []}
	srv.set("_storage", [st])
	srv.set("_inventori_klien", {email: [_item("item_0009", "Steel", "", "", 1)]})
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "simpan", "id": "item_0009", "jumlah": -1})
	var st_simpan: Array = ((srv.get("_storage") as Array)[0] as Dictionary).get("simpanan", [])
	_semak(_kumpul_ikon(st_simpan, "item_0009") == STEEL_IKON,
		"I10: Player->Storage isi ikon_path")
	srv.set("_inventori_klien", {email: []})
	srv.call("_storage_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "ambil", "id": "item_0009", "jumlah": -1})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(_kumpul_ikon(inv, "item_0009") == STEEL_IKON,
		"I11: Storage->Player kembali dengan ikon_path")

	# 6) Drop dari inventori ke beg mengekalkan ikon_path.
	srv.set("_inventori_klien", {email: [_item("item_0002", "Meteorite Ice", ICE_IKON, "", 1)]})
	srv.set("_beg", {})
	srv.set("_beg_id_seterusnya", 1)
	srv.call("_inventori_drop", 7, {"sumber": "pemain", "id": "item_0002", "jumlah": 1})
	var ada_ikon := false
	for b in (srv.get("_beg") as Dictionary).values():
		if typeof(b) == TYPE_DICTIONARY and _kumpul_ikon(b.get("simpanan", []), "item_0002") == ICE_IKON:
			ada_ikon = true
	_semak(ada_ikon, "I12: Drop Player->Bag simpan ikon_path")

	# 7) NetworkManager: laluan_ikon_item terima medan "ikon" jenis rentetan.
	_semak(NetworkManager.laluan_ikon_item({"ikon": ICE_IKON}) == ICE_IKON,
		"I13: NetworkManager.laluan_ikon_item fallback medan ikon rentetan")
	_semak(NetworkManager.laluan_ikon_item({"ikon_path": STEEL_IKON}) == STEEL_IKON,
		"I14: NetworkManager.laluan_ikon_item guna ikon_path")
	_semak(str(srv.call("_laluan_ikon_item", {"id": "item_0046"})) == OXY_IKON
			and NetworkManager.laluan_ikon_item({"id": "item_0046"}) == OXY_IKON,
		"I15: ikon Oxyfuel fallback ikut id di server dan NetworkManager")
	var scene_oxy := load("res://scene/Item/0046Oxyfuel/Oxyfuel.tscn") as PackedScene
	var item_oxy = scene_oxy.instantiate() if scene_oxy != null else null
	_semak(item_oxy != null and str(item_oxy.id_barang) == "item_0046"
			and str(item_oxy.nama_barang) == "Oxyfuel" and str(item_oxy.category) == "Refined"
			and item_oxy.ikon_barang is Texture2D
			and InventoriSusunRef.kategori_item("item_0046") == "Refined"
			and InventoriSusunRef.boleh_stack("item_0046"),
		"I16: item Oxyfuel ada metadata, ikon dan boleh stack")
	if item_oxy != null:
		item_oxy.free()

	srv.free()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
