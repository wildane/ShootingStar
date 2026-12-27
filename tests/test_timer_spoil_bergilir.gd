extends Node

## Ujian headless timer makanan spoil bergilir (SP & server MP):
## - 5 Space Fish Fillet (D=300s) spoil satu per satu setiap D, bukan serentak.
## - Cooked Fish/Fish Soup guna D=600s; Bottle of Water tiada timer.
## - Makan satu unit tidak ubah cap/timer baki stack.
## - Item baharu dalam stack beku dapat cap max+D (bukan rujuk+D).
## Server MP guna StatusPemain yang sama (tiada logik berasingan).

const STATUS := preload("res://scene/astro/StatusPemain.gd")
const FILET := "item_0005"
const MASAK := "item_0034"
const AIR := "item_0010"
const BASI := "item_0036"
const FAIL_SERVER := [
	"user://pemain_inventori.json",
	"user://kapal_server.json",
	"user://storage_state.json",
	"user://beg_server.json",
]
var lulus: bool = true
var _sandaran: Dictionary = {}

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _entri(id: String, qty: int) -> Dictionary:
	return {"id": id, "nama": id, "ikon_path": "", "scene_path": "", "kuantiti": qty}

func _caps(e: Dictionary) -> Array:
	var out: Array = []
	if typeof(e.get("masa_tamat", null)) == TYPE_ARRAY:
		for v in e.get("masa_tamat", []):
			out.append(float(v))
	return out

func _cari(senarai: Array, id: String) -> Dictionary:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			return e
	return {}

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

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	_uji_sp()
	_uji_server()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

func _uji_sp() -> void:
	var inv = get_node("/root/InventoryManager")
	var inv_asal: Array = inv.senarai_barang.duplicate(true)
	var t0: float = 1000000.0

	# 5 Space Fish Fillet: cap bergilir t+D .. t+5D.
	var filet := _entri(FILET, 5)
	STATUS.tambah_tamat(filet, 5, [], t0)
	var caps: Array = _caps(filet)
	var janjang: bool = caps.size() == 5
	for i in caps.size():
		if absf(float(caps[i]) - (t0 + 300.0 * float(i + 1))) > 0.01:
			janjang = false
	_semak(janjang, "SPT1: 5 Space Fish Fillet dapat cap bergilir t+300..t+1500")

	inv.senarai_barang = [filet]
	var ok_spoil: bool = true
	for i in 5:
		var tamat: float = float(caps[i])
		var sebelum: int = inv.proses_tamat_makanan(tamat - 0.5)
		var sekarang: int = inv.proses_tamat_makanan(tamat + 0.001)
		var e_f: Dictionary = _cari(inv.senarai_barang, FILET)
		var e_b: Dictionary = _cari(inv.senarai_barang, BASI)
		var q_f: int = int(e_f.get("kuantiti", 0))
		var q_b: int = int(e_b.get("kuantiti", 0))
		var sisa: Array = _caps(e_f)
		if sebelum != 0 or sekarang != 1 or q_f != 4 - i or q_b != i + 1 \
				or sisa.size() != 4 - i:
			ok_spoil = false
			print("  [DEBUG] i=%d sebelum=%d sekarang=%d fillet=%d basi=%d"
				% [i, sebelum, sekarang, q_f, q_b])
		if not sisa.is_empty() and absf(float(sisa[0]) - float(caps[i + 1])) > 0.001:
			ok_spoil = false
	_semak(ok_spoil,
		"SPT2: 5 fillet spoil satu per satu setiap 300s (4+1, 3+2, ..., 0+5)")

	# Makan satu unit tidak ubah timer baki stack (Cooked Fish D=600s).
	var masak := _entri(MASAK, 5)
	STATUS.tambah_tamat(masak, 5, [], t0)
	var caps_m: Array = _caps(masak)
	var janjang_m: bool = caps_m.size() == 5
	for i in caps_m.size():
		if absf(float(caps_m[i]) - (t0 + 600.0 * float(i + 1))) > 0.01:
			janjang_m = false
	_semak(janjang_m, "SPT3: 5 Cooked Fish dapat cap bergilir setiap 600s")
	var baki_awal: float = STATUS.baki_masa_saat(masak, t0 + 100.0)
	inv.senarai_barang = [masak]
	var ok_makan: bool = bool(inv.tolak_item(MASAK, 1))
	var sisa_masak: Dictionary = _cari(inv.senarai_barang, MASAK)
	var caps_baki: Array = _caps(sisa_masak)
	var baki_baru: float = STATUS.baki_masa_saat(sisa_masak, t0 + 100.0)
	var sama: bool = caps_baki.size() == 4 and int(sisa_masak.get("kuantiti", 0)) == 4
	for i in mini(4, caps_baki.size()):
		if absf(float(caps_baki[i]) - float(caps_m[i])) > 0.0001:
			sama = false
	_semak(ok_makan and sama and absf(baki_baru - baki_awal) < 0.0001 \
		and absf(baki_awal - 500.0) < 0.01,
		"SPT4: makan 1 Cooked Fish kekalkan cap awal 4 unit (baki %.0fs)" % baki_baru)

	# Bottle of Water tiada timer.
	var air := _entri(AIR, 5)
	STATUS.tambah_tamat(air, 5, [], t0)
	_semak(not air.has("masa_tamat") and not STATUS.adalah_makanan_bertimer(AIR),
		"SPT5: Bottle of Water tiada timer spoil")

	# Item baharu masuk stack beku: cap sambung selepas cap paling lewat (max+D).
	var pause: float = t0 - 50.0
	var beku := _entri(MASAK, 3)
	beku["masa_tamat"] = [pause + 100.0, pause + 200.0]
	beku["timer_pause_mula"] = pause
	STATUS.tambah_tamat(beku, 1, [], t0, true)
	var caps_b: Array = _caps(beku)
	_semak(caps_b.size() == 3 \
		and absf(float(caps_b[2]) - (pause + 200.0 + 600.0)) < 0.01 \
		and is_equal_approx(float(beku.get("timer_pause_mula", 0.0)), pause),
		"SPT6: item baharu dalam stack beku dapat cap max+D (bukan rujuk+D)")
	STATUS.cairkan_tamat(beku, t0 + 100.0)
	var sisa_b: Array = _caps(beku)
	_semak(sisa_b.size() == 3 and absf(float(sisa_b[2]) - (t0 + 900.0)) < 0.01 \
		and not beku.has("timer_pause_mula"),
		"SPT7: selepas dicairkan baki masa cap baharu dikekalkan")

	inv.senarai_barang = inv_asal

func _uji_server() -> void:
	_sandaran_fail_server()
	var srv = load("res://server/server_storage.gd").new()
	var email := "ujitimer@shootingstar.test"
	var t0: float = 1000000.0

	# Server MP: 5 fillet spoil satu per satu setiap 300s melalui tick server.
	var filet := _entri(FILET, 5)
	STATUS.tambah_tamat(filet, 5, [], t0)
	var caps: Array = _caps(filet)
	srv.set("_inventori_klien", {email: [filet]})
	var ok_spoil: bool = caps.size() == 5
	for i in 5:
		if i < caps.size():
			var tamat: float = float(caps[i])
			var sebelum: int = int(srv.call("_tick_tamat_makanan", tamat - 0.5))
			var sekarang: int = int(srv.call("_tick_tamat_makanan", tamat + 0.001))
			var senarai: Array = (srv.get("_inventori_klien") as Dictionary).get(email, [])
			var q_f: int = int(_cari(senarai, FILET).get("kuantiti", 0))
			var q_b: int = int(_cari(senarai, BASI).get("kuantiti", 0))
			if sebelum != 0 or sekarang != 1 or q_f != 4 - i or q_b != i + 1:
				ok_spoil = false
				print("  [DEBUG] MP i=%d sebelum=%d sekarang=%d fillet=%d basi=%d"
					% [i, sebelum, sekarang, q_f, q_b])
	_semak(ok_spoil,
		"MPT1: server 5 fillet spoil satu per satu setiap 300s (4+1, ..., 0+5)")

	# Server MP: makan satu unit tidak ubah cap/timer baki.
	var masak := _entri(MASAK, 5)
	STATUS.tambah_tamat(masak, 5, [], t0)
	var caps_m: Array = _caps(masak)
	srv.set("_inventori_klien", {email: [masak]})
	var ok_makan: bool = bool(srv.call("_vital_tolak_item", email, MASAK, 1))
	var senarai_m: Array = (srv.get("_inventori_klien") as Dictionary).get(email, [])
	var e_m: Dictionary = senarai_m[0] if not senarai_m.is_empty() else {}
	var caps_b: Array = _caps(e_m)
	var sama: bool = caps_b.size() == 4 and int(e_m.get("kuantiti", 0)) == 4
	for i in mini(4, caps_b.size()):
		if absf(float(caps_b[i]) - float(caps_m[i])) > 0.0001:
			sama = false
	_semak(ok_makan and sama,
		"MPT2: server makan 1 Cooked Fish kekalkan cap awal 4 unit")

	srv.free()
	_pulih_fail_server()
