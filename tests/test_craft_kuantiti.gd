extends Node2D

## Ujian headless: craft kuantiti > 1 dan Max untuk Smelter dan Kitchen (SP & MP).
## - Tekan Craft dengan quantity N / Max: bilangan unit dalam queue (jumlah/baki)
##   mesti N atau maksimum yang muat kapasiti output dan bahan.
## - Setiap unit siap satu per satu, output bertambah ikut bilangan unit.
## - Bahan ditolak ikut bilangan unit yang diqueue sahaja; lebihan kekal.
## - Max mengira kapasiti output yang tinggal dan bahan yang ada.
## - Klien MP menghantar kuantiti yang dipilih (bukan sentiasa 1) dan server
##   MP memakai logik yang sama untuk resipi/kuantiti/craft/tick.
## Fail data server sebenar disandarkan dan dipulihkan di akhir ujian.

const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const FAIL_SERVER := [
	"user://pemain_inventori.json",
	"user://smelter_base.json",
	"user://smelter_pemain_state.json",
	"user://smelter_plan_state.json",
	"user://kitchen_pemain_state.json",
	"user://kitchen_plan_state.json",
	"user://fabricator_pemain_state.json",
	"user://fabricator_plan_state.json",
]

const ORE := "item_0001"
const ICE := "item_0002"
const FILLET := "item_0005"
const WATER := "item_0010"
const STEEL := "item_0009"
const PROTEIN := "item_0012"
const BIO_OIL := "item_0006"
const OXYGEN_CAN := "item_0011"
const OXYFUEL := "item_0046"

var lulus: bool = true
var _sandaran: Dictionary = {}


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _item(id: String, nama: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q}


func _srv_item(id: String, nama: String, q: int) -> Dictionary:
	return {"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": q}


func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))


func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _jumlah_inv(id: String) -> int:
	return _jumlah(get_node("/root/InventoryManager").senarai_barang, id)


func _jumlah_keluar(perabot: Node, id: String) -> int:
	return _jumlah(perabot.get("inventori_perabot"), id)


func _set_output(perabot: Node, senarai: Array) -> void:
	var arr: Array = perabot.get("inventori_perabot")
	arr.clear()
	for e in senarai:
		arr.append(e)
	perabot.call("_kemas_kini_hasil")


func _dummy(n: int) -> Array:
	var ids := ["item_0017", "item_0019", "item_0020", "item_0021", "item_0022",
		"item_0023", "item_0024", "item_0025", "item_0026", "item_0027"]
	var hasil: Array = []
	for i in mini(n, ids.size()):
		hasil.append({"id": str(ids[i]), "nama": "Dummy%d" % i, "ikon": "",
			"scene_path": "", "kuantiti": 1})
	return hasil


func _sandaran_fail_server() -> void:
	for p in FAIL_SERVER:
		if FileAccess.file_exists(p):
			_sandaran[p] = FileAccess.get_file_as_bytes(p)
		else:
			_sandaran[p] = null


func _pulih_fail_server() -> void:
	for p in FAIL_SERVER:
		var data = _sandaran.get(p, null)
		if data == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			continue
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()


func _jalan() -> void:
	await get_tree().process_frame
	await _uji_sp_smelter()
	await _uji_sp_kitchen()
	await _uji_mp_klien()
	await _uji_mp_server()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


# ==========================================================
# SP: SMELTER
# ==========================================================
func _habiskan_sp(perabot: Node) -> int:
	var langkah := 0
	while bool(perabot.get("sedang_lebur")) and langkah < 200:
		perabot.call("_process", float(perabot.get("MASA_LEBUR")) + 0.01)
		langkah += 1
	return langkah


func _uji_sp_smelter() -> void:
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	await get_tree().process_frame
	smelter.call("set_power_status", true)
	# Resipi 0 Steel: 3 ore + 1 ice -> 1 steel.
	# 1) Quantity 3 diminta -> queue 3, bahan 9 ore + 3 ice ditolak, output 3.
	_set_output(smelter, [])
	_set_inv([_item(ORE, "Basic Iron Ore", 9), _item(ICE, "Meteorite Ice", 3)])
	smelter.set("kuantiti_pilihan", 3)
	smelter.call("_on_craft_baris", 0)
	_semak(int(smelter.get("_jumlah_batch")) == 3 and int(smelter.get("_baki_batch")) == 3
			and bool(smelter.get("sedang_lebur")),
		"S1: SP Smelter quantity 3 -> queue 3 unit")
	# 1 unit sedang diproses (bahan sudah ditolak dari slot output); baki 2 unit
	# bahan masih dalam slot output.
	_semak(_jumlah_inv(ORE) == 0 and _jumlah_inv(ICE) == 0
			and _jumlah_keluar(smelter, ORE) == 6 and _jumlah_keluar(smelter, ICE) == 2,
		"S2: SP Smelter tolak tepat 9 ore + 3 ice untuk 3 unit")
	var sebelum := 0
	var bertambah_ikut_unit := true
	for i in 3:
		smelter.call("_process", 3.01)
		var kini := _jumlah_keluar(smelter, STEEL)
		if kini != sebelum + 1:
			bertambah_ikut_unit = false
		sebelum = kini
	_semak(bertambah_ikut_unit and _jumlah_keluar(smelter, STEEL) == 3
			and not bool(smelter.get("sedang_lebur")),
		"S3: SP Smelter siapkan 3 unit satu per satu, output steel = 3")
	_semak(int(smelter.get("_jumlah_batch")) == 0 and int(smelter.get("_baki_batch")) == 0
			and int(smelter.get("kuantiti_pilihan")) == 1,
		"S4: SP Smelter queue kosong dan kuantiti kembali 1 selepas habis")

	# 2) Max ikut bahan: ore 15 (5 unit), ice 4 (4 unit) -> Max = 4.
	_set_output(smelter, [])
	_set_inv([_item(ORE, "Basic Iron Ore", 15), _item(ICE, "Meteorite Ice", 4)])
	smelter.call("_on_maks_kad", 0)
	_semak(int(smelter.get("kuantiti_pilihan")) == 4,
		"S5: SP Smelter Max = 4 ikut bahan (ice had)")
	smelter.call("_on_craft_baris", 0)
	_semak(int(smelter.get("_jumlah_batch")) == 4 and int(smelter.get("_baki_batch")) == 4,
		"S6: SP Smelter Max -> queue 4 unit")
	_habiskan_sp(smelter)
	_semak(_jumlah_keluar(smelter, STEEL) == 4 and _jumlah_inv(ORE) == 3
			and _jumlah_inv(ICE) == 0,
		"S7: SP Smelter Max habis 4 unit; lebihan 3 ore kekal di beg")

	# 3) Quantity > bahan: minta 5, bahan cukup 2 unit (ore 7, ice 3) -> queue 2.
	_set_output(smelter, [])
	_set_inv([_item(ORE, "Basic Iron Ore", 7), _item(ICE, "Meteorite Ice", 3)])
	smelter.set("kuantiti_pilihan", 5)
	smelter.call("_on_craft_baris", 0)
	_semak(int(smelter.get("_jumlah_batch")) == 2 and int(smelter.get("_baki_batch")) == 2
			and int(smelter.get("kuantiti_pilihan")) == 5,
		"S8: SP Smelter minta 5, bahan cukup 2 -> queue 2 unit sahaja")
	_habiskan_sp(smelter)
	_semak(_jumlah_inv(ORE) == 1 and _jumlah_inv(ICE) == 1
			and _jumlah_keluar(smelter, STEEL) == 2,
		"S9: SP Smelter tolak bahan ikut 2 unit; lebihan 1 ore + 1 ice kekal")

	# 4) Max ikut kapasiti output: 7 slot dummy -> muat (7+2 bahan+1 hasil=10),
	#    8 slot dummy -> 11 > 10, tiada ruang.
	_set_output(smelter, _dummy(7))
	_set_inv([_item(ORE, "Basic Iron Ore", 30), _item(ICE, "Meteorite Ice", 10)])
	smelter.call("_on_maks_kad", 0)
	_semak(int(smelter.get("kuantiti_pilihan")) == 10,
		"S10: SP Smelter Max ikut bahan apabila 7 slot output dipakai (max 10)")
	smelter.call("_on_craft_baris", 0)
	_semak(int(smelter.get("_jumlah_batch")) == 10,
		"S11: SP Smelter queue 10 unit muat dalam kapasiti output")
	_habiskan_sp(smelter)
	_semak((smelter.get("inventori_perabot") as Array).size() == 8
			and _jumlah_keluar(smelter, STEEL) == 10,
		"S12: SP Smelter 7 dummy + 1 stack steel = 8 entri, output 10 steel")

	_set_output(smelter, _dummy(8))
	_set_inv([_item(ORE, "Basic Iron Ore", 30), _item(ICE, "Meteorite Ice", 10)])
	_semak(int(smelter.call("_maks_unit_resipi", 0)) == 0,
		"S13: SP Smelter Max = 0 bila output tidak cukup ruang (8+3 > 10; maks=%d slot=%d out=%d)" % [int(smelter.call("_maks_unit_resipi", 0)), (smelter.get("_hasil_slot") as Array).size(), (smelter.get("inventori_perabot") as Array).size()])
	smelter.call("_on_craft_baris", 0)
	_semak(not bool(smelter.get("sedang_lebur")) and _jumlah_inv(ORE) == 30
			and _jumlah_inv(ICE) == 10,
		"S14: SP Smelter tiada craft/tiada bahan ditolak bila output penuh")
	# Resipi Oxyfuel (indeks 2): 1 Bio Oil + 1 Meteorite Ice + 1 Oxygen Can.
	_set_output(smelter, [])
	_set_inv([_item(BIO_OIL, "Bioluminescent Oil", 1), _item(ICE, "Meteorite Ice", 1), _item(OXYGEN_CAN, "Oxygen Can", 1)])
	smelter.call("_kemas_kini_ui")
	var kad_oxy: Control = smelter.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadOxyfuel") as Control
	_semak((smelter.get("senarai_resipi") as Array).size() == 5
			and (smelter.get("kad_ui") as Array).size() == 5
			and str((smelter.get("senarai_resipi") as Array)[2].get("nama", "")) == "Oxyfuel"
			and kad_oxy != null and kad_oxy.visible,
		"S15: SP Smelter ada 5 resipi/kad termasuk Oxyfuel di indeks 2")
	smelter.set("resipi_semasa", 2)
	smelter.set("kuantiti_pilihan", 1)
	smelter.call("_on_craft_baris", 2)
	_habiskan_sp(smelter)
	_semak(_jumlah_keluar(smelter, OXYFUEL) == 1 and _jumlah_inv(BIO_OIL) == 0
			and _jumlah_inv(ICE) == 0 and _jumlah_inv(OXYGEN_CAN) == 0,
		"S16: SP Smelter craft Oxyfuel guna 1 Bio Oil + 1 Meteorite Ice + 1 Oxygen Can")
	smelter.queue_free()
	await get_tree().process_frame


# ==========================================================
# SP: KITCHEN
# ==========================================================
func _uji_sp_kitchen() -> void:
	var kitchen: Node2D = KITCHEN.instantiate()
	add_child(kitchen)
	await get_tree().process_frame
	kitchen.call("set_power_status", true)
	# Resipi 0 Protein Drink: 1 water + 1 fillet -> 1 protein.
	_set_output(kitchen, [])
	_set_inv([_item(WATER, "Bottle of Water", 4), _item(FILLET, "Space Fish Fillet", 4)])
	kitchen.set("kuantiti_pilihan", 3)
	kitchen.call("_on_craft_baris", 0)
	_semak(int(kitchen.get("_jumlah_batch")) == 3 and int(kitchen.get("_baki_batch")) == 3
			and bool(kitchen.get("sedang_lebur")),
		"K1: SP Kitchen quantity 3 -> queue 3 unit")
	_semak(_jumlah_inv(WATER) == 1 and _jumlah_inv(FILLET) == 1
			and _jumlah_keluar(kitchen, WATER) == 2 and _jumlah_keluar(kitchen, FILLET) == 2,
		"K2: SP Kitchen tolak tepat 3 water + 3 fillet; lebihan 1+1 kekal")
	kitchen.call("_process", 3.01)
	_semak(_jumlah_keluar(kitchen, PROTEIN) == 1 and int(kitchen.get("_baki_batch")) == 2,
		"K3: SP Kitchen unit 1 siap, 2 unit lagi dalam queue")
	var sebelum := 1
	var bertambah := true
	for i in 2:
		kitchen.call("_process", 3.01)
		var kini := _jumlah_keluar(kitchen, PROTEIN)
		if kini != sebelum + 1:
			bertambah = false
		sebelum = kini
	_semak(bertambah and _jumlah_keluar(kitchen, PROTEIN) == 3
			and not bool(kitchen.get("sedang_lebur")),
		"K4: SP Kitchen habiskan 3 unit satu per satu, protein = 3")

	# Max ikut bahan: water 5, fillet 4 -> Max = 4.
	_set_output(kitchen, [])
	_set_inv([_item(WATER, "Bottle of Water", 5), _item(FILLET, "Space Fish Fillet", 4)])
	kitchen.call("_on_maks_kad", 0)
	_semak(int(kitchen.get("kuantiti_pilihan")) == 4,
		"K5: SP Kitchen Max = 4 ikut bahan")
	kitchen.call("_on_craft_baris", 0)
	_semak(int(kitchen.get("_jumlah_batch")) == 4,
		"K6: SP Kitchen Max -> queue 4 unit")
	_habiskan_sp(kitchen)
	_semak(_jumlah_keluar(kitchen, PROTEIN) == 4 and _jumlah_inv(WATER) == 1
			and _jumlah_inv(FILLET) == 0,
		"K7: SP Kitchen Max habis 4 unit; lebihan 1 water kekal")

	# Minta 5 dengan bahan cukup 2 -> queue 2, baki bahan tidak ditolak lebih.
	_set_output(kitchen, [])
	_set_inv([_item(WATER, "Bottle of Water", 2), _item(FILLET, "Space Fish Fillet", 2)])
	kitchen.set("kuantiti_pilihan", 5)
	kitchen.call("_on_craft_baris", 0)
	_semak(int(kitchen.get("_jumlah_batch")) == 2 and _jumlah_inv(WATER) == 0
			and _jumlah_inv(FILLET) == 0,
		"K8: SP Kitchen minta 5, bahan cukup 2 -> queue 2 unit sahaja")
	_habiskan_sp(kitchen)
	_semak(_jumlah_keluar(kitchen, PROTEIN) == 2,
		"K9: SP Kitchen output bertambah 2 unit protein")
	kitchen.queue_free()
	await get_tree().process_frame


# ==========================================================
# MP: KLIEN HANTAR KUANTITI YANG DIPILIH
# ==========================================================
func _uji_mp_klien() -> void:
	var asal_aktif := bool(NetworkManager.aktif)
	var asal_ready := bool(NetworkManager.is_ready)
	var asal_server := bool(NetworkManager.mod_server)
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	await get_tree().process_frame
	# State server: resipi 0, kuantiti 3 dipilih (cth. selepas butang Max/+).
	smelter.call("_pakai_keadaan", {
		"resipi": 0, "kuantiti": 3, "sedang": false, "berhenti": false,
		"baki": 0, "jumlah": 0, "unit_selesai": 0, "progres": 0.0, "hasil": [],
	})
	smelter.call("_klien_craft", 0)
	var niat: Dictionary = smelter.get("_niat_server")
	_semak(int(niat.get("resipi", -1)) == 0 and int(niat.get("kuantiti", 0)) == 3,
		"M1: klien MP Smelter hantar kuantiti 3 (bukan 1) bila Craft ditekan")
	# Kad lain yang ditekan -> resipi baharu dengan kuantiti 1 (sama seperti SP).
	smelter.call("_klien_craft", 1)
	niat = smelter.get("_niat_server")
	_semak(int(niat.get("resipi", -1)) == 1 and int(niat.get("kuantiti", 0)) == 1,
		"M2: klien MP Smelter kad lain -> resipi 1, kuantiti 1")
	smelter.queue_free()
	await get_tree().process_frame
	var kitchen: Node2D = KITCHEN.instantiate()
	add_child(kitchen)
	await get_tree().process_frame
	kitchen.call("_pakai_keadaan", {
		"resipi": 0, "kuantiti": 4, "sedang": false, "berhenti": false,
		"baki": 0, "jumlah": 0, "unit_selesai": 0, "progres": 0.0, "hasil": [],
	})
	kitchen.call("_klien_craft", 0)
	niat = kitchen.get("_niat_server")
	_semak(int(niat.get("resipi", -1)) == 0 and int(niat.get("kuantiti", 0)) == 4,
		"M3: klien MP Kitchen hantar kuantiti 4 (bukan 1)")
	kitchen.queue_free()
	await get_tree().process_frame
	NetworkManager.aktif = asal_aktif
	NetworkManager.is_ready = asal_ready
	NetworkManager.mod_server = asal_server


# ==========================================================
# MP: SERVER (LOGIK SAMA SP)
# ==========================================================
func _srv_pasang(srv, email: String, inv_senarai: Array) -> void:
	srv.set("_klien", {7: {"email": email, "pos": Vector2.ZERO,
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	srv.set("_inventori_klien", {email: inv_senarai})

func _srv_jumlah(srv, email: String, id: String) -> int:
	return _jumlah(srv.call("_konteks_inventori_email", email), id)

func _srv_hasil_jumlah(k: Dictionary, id: String) -> int:
	return _jumlah(k.get("hasil", []), id)


func _uji_mp_server() -> void:
	_sandaran_fail_server()
	var srv = load("res://server/server_kitchen.gd").new()
	var email := "ujicraft@shootingstar.test"

	# --- Smelter base MP: quantity 3 & Max/cap bahan ---
	_srv_pasang(srv, email, [_srv_item(ORE, "Basic Iron Ore", 15), _srv_item(ICE, "Meteorite Ice", 5)])
	srv.set("_smelter", srv.call("_smelter_kosong"))
	srv.call("_smelter_aksi", 7, {"aksi": "kuantiti", "resipi": 0, "kuantiti": 3})
	var sm: Dictionary = srv.get("_smelter")
	_semak(int(sm.get("kuantiti", 0)) == 3,
		"M4: MP Smelter aksi kuantiti resipi 0 -> kuantiti 3 (tidak reset 1)")
	srv.call("_smelter_aksi", 7, {"aksi": "craft", "resipi": 0, "kuantiti": 3})
	sm = srv.get("_smelter")
	_semak(int(sm.get("jumlah", 0)) == 3 and int(sm.get("baki", 0)) == 3
			and bool(sm.get("sedang", false)),
		"M5: MP Smelter craft 3 -> queue 3 unit")
	_semak(_srv_jumlah(srv, email, ORE) == 6 and _srv_jumlah(srv, email, ICE) == 2
			and _srv_hasil_jumlah(sm, ORE) == 6 and _srv_hasil_jumlah(sm, ICE) == 2,
		"M6: MP Smelter tolak tepat 9 ore + 3 ice; lebihan kekal di beg")
	var sebelum := 0
	var bertambah := true
	for i in 3:
		srv.call("_tick_smelter", 1.6)
		sm = srv.get("_smelter")
		var kini := _srv_hasil_jumlah(sm, STEEL)
		if kini != sebelum + 1:
			bertambah = false
		sebelum = kini
	_semak(bertambah and _srv_hasil_jumlah(sm, STEEL) == 3
			and not bool(sm.get("sedang", false)),
		"M7: MP Smelter siapkan 3 unit satu per satu, output steel = 3")

	# Minta 99 dengan bahan cukup 10 -> queue 10 (bukan 1, bukan lebih bahan).
	_srv_pasang(srv, email, [_srv_item(ORE, "Basic Iron Ore", 30), _srv_item(ICE, "Meteorite Ice", 12)])
	srv.set("_smelter", srv.call("_smelter_kosong"))
	srv.call("_smelter_aksi", 7, {"aksi": "craft", "resipi": 0, "kuantiti": 99})
	sm = srv.get("_smelter")
	_semak(int(sm.get("jumlah", 0)) == 10 and int(sm.get("baki", 0)) == 10,
		"M8: MP Smelter minta 99 -> queue 10 ikut bahan")
	var langkah := 0
	while bool(sm.get("sedang", false)) and langkah < 30:
		srv.call("_tick_smelter", 1.6)
		sm = srv.get("_smelter")
		langkah += 1
	_semak(_srv_hasil_jumlah(sm, STEEL) == 10 and _srv_jumlah(srv, email, ORE) == 0
			and _srv_jumlah(srv, email, ICE) == 2,
		"M9: MP Smelter habis 10 unit; lebihan 2 ice kekal")

	# --- Smelter pemain MP: Oxyfuel resipi 2, server sahkan bahan/output ---
	var sp: Dictionary = srv.call("_smelter_pemain_default")
	sp["x"] = 0.0
	sp["y"] = 0.0
	_srv_pasang(srv, email, [_srv_item(BIO_OIL, "Bioluminescent Oil", 1), _srv_item(ICE, "Meteorite Ice", 1), _srv_item(OXYGEN_CAN, "Oxygen Can", 1)])
	srv.set("_smelter_pemain", [sp])
	var sp_s: Dictionary = (srv.get("_smelter_pemain") as Array)[0]
	srv.call("_smelter_pemain_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "craft", "resipi": 2, "kuantiti": 1}, Vector2.ZERO, sp_s, email)
	var langkah_oxy := 0
	while bool(sp_s.get("sedang", false)) and langkah_oxy < 5:
		srv.call("_tick_smelter_pemain", 1.6)
		langkah_oxy += 1
	_semak(_srv_hasil_jumlah(sp_s, OXYFUEL) == 1 and _srv_jumlah(srv, email, BIO_OIL) == 0
			and _srv_jumlah(srv, email, ICE) == 0 and _srv_jumlah(srv, email, OXYGEN_CAN) == 0
			and int(sp_s.get("resipi", -1)) == 2,
		"M9b: MP Smelter pemain craft Oxyfuel (resipi 2) dan server tolak bahan tepat")

	# --- Kitchen MP: quantity 3 dan Max ikut bahan ---
	var kc: Dictionary = srv.call("_kitchen_pemain_default")
	kc["x"] = 0.0
	kc["y"] = 0.0
	kc["hp"] = 10
	_srv_pasang(srv, email, [_srv_item(WATER, "Bottle of Water", 4), _srv_item(FILLET, "Space Fish Fillet", 4)])
	srv.set("_kitchen_pemain", [kc])
	srv.call("_kitchen_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "kuantiti", "resipi": 0, "kuantiti": 3})
	var k0: Dictionary = (srv.get("_kitchen_pemain") as Array)[0]
	_semak(int(k0.get("kuantiti", 0)) == 3,
		"M10: MP Kitchen aksi kuantiti -> kuantiti 3")
	srv.call("_kitchen_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "craft", "resipi": 0, "kuantiti": 3})
	k0 = (srv.get("_kitchen_pemain") as Array)[0]
	_semak(int(k0.get("jumlah", 0)) == 3 and int(k0.get("baki", 0)) == 3
			and bool(k0.get("sedang", false)),
		"M11: MP Kitchen craft 3 -> queue 3 unit")
	_semak(_srv_jumlah(srv, email, WATER) == 1 and _srv_jumlah(srv, email, FILLET) == 1
			and _srv_hasil_jumlah(k0, WATER) == 2 and _srv_hasil_jumlah(k0, FILLET) == 2,
		"M12: MP Kitchen tolak tepat 3 water + 3 fillet; lebihan kekal")
	sebelum = 0
	bertambah = true
	for i in 3:
		srv.call("_tick_kitchen_pemain", 1.6)
		k0 = (srv.get("_kitchen_pemain") as Array)[0]
		var kini2 := _srv_hasil_jumlah(k0, PROTEIN)
		if kini2 != sebelum + 1:
			bertambah = false
		sebelum = kini2
	_semak(bertambah and _srv_hasil_jumlah(k0, PROTEIN) == 3
			and not bool(k0.get("sedang", false)),
		"M13: MP Kitchen siapkan 3 unit satu per satu, protein = 3")

	# Max/request 99 dengan bahan cukup 8 -> queue 8.
	kc = srv.call("_kitchen_pemain_default")
	kc["x"] = 0.0
	kc["y"] = 0.0
	kc["hp"] = 10
	_srv_pasang(srv, email, [_srv_item(WATER, "Bottle of Water", 12), _srv_item(FILLET, "Space Fish Fillet", 8)])
	srv.set("_kitchen_pemain", [kc])
	srv.call("_kitchen_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "craft", "resipi": 0, "kuantiti": 99})
	k0 = (srv.get("_kitchen_pemain") as Array)[0]
	_semak(int(k0.get("jumlah", 0)) == 8 and int(k0.get("baki", 0)) == 8,
		"M14: MP Kitchen minta 99 -> queue 8 ikut bahan")
	langkah = 0
	while bool(k0.get("sedang", false)) and langkah < 30:
		srv.call("_tick_kitchen_pemain", 1.6)
		k0 = (srv.get("_kitchen_pemain") as Array)[0]
		langkah += 1
	_semak(_srv_hasil_jumlah(k0, PROTEIN) == 8 and _srv_jumlah(srv, email, WATER) == 4
			and _srv_jumlah(srv, email, FILLET) == 0,
		"M15: MP Kitchen habis 8 unit; lebihan 4 water kekal")

	# --- Fabricator MP: Max ikut kapasiti output non-stack (drone) ---
	var fab: Dictionary = srv.call("_fabricator_pemain_default")
	fab["x"] = 0.0
	fab["y"] = 0.0
	fab["hp"] = 10
	var hasil_fab: Array = []
	var dummy_ids := ["item_0017", "item_0019", "item_0020", "item_0021", "item_0022",
		"item_0023", "item_0024", "item_0025"]
	for i in 8:
		hasil_fab.append({"id": str(dummy_ids[i]), "nama": "Dummy%d" % i, "ikon": "",
			"scene_path": "", "kuantiti": 1})
	fab["hasil"] = hasil_fab
	_srv_pasang(srv, email, [_srv_item(ORE, "Basic Iron Ore", 100)])
	srv.set("_fabricator_pemain", [fab])
	srv.call("_fabricator_pemain_aksi", 7, {"x": 0.0, "y": 0.0, "aksi": "craft",
		"resipi": 0, "kuantiti": 5}, Vector2.ZERO, fab, email)
	var f0: Dictionary = (srv.get("_fabricator_pemain") as Array)[0]
	_semak(int(f0.get("jumlah", 0)) == 1 and int(f0.get("baki", 0)) == 1,
		"M16: MP Fabricator Max ikut kapasiti output -> queue 1 drone sahaja")
	srv.call("_tick_fabricator_pemain", 1.6)
	f0 = (srv.get("_fabricator_pemain") as Array)[0]
	_semak((f0.get("hasil", []) as Array).size() == 9 and _srv_hasil_jumlah(f0, "drone_ringan") == 1
			and not bool(f0.get("sedang", false)) and _srv_jumlah(srv, email, ORE) == 95,
		"M17: MP Fabricator siapkan 1 drone; 95 ore kekal, output 9 entri (8 dummy + 1 drone)")

	srv.free()
	_pulih_fail_server()
