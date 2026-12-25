extends Node2D

## Ujian headless bunyi transfer storage SP/MP.
## SP memainkan Sfx.mainkan("klik", -8.0) selepas pindahan berjaya.
## Klien MP mesti memainkan bunyi yang sama pada semua laluan pindah item
## (pindah satu, simpan, ambil, naik semua, turun semua) tanpa mengubah data
## tempatan atau logik server-authoritative.

const STORAGE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const ID_ORE := "item_0001"
const ID_STEEL := "item_0009"

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _pool_klik() -> Array:
	return (Sfx.get("_pemain") as Dictionary).get("klik", []) as Array


func _gil_klik() -> int:
	return int((Sfx.get("_giliran") as Dictionary).get("klik", 0))


func _klik_delta(sebelum: int) -> int:
	return posmod(_gil_klik() - sebelum, maxi(1, _pool_klik().size()))


func _semak_klik(sebelum: int, jangka: int, label: String) -> void:
	var delta: int = _klik_delta(sebelum)
	var semak_aras: bool = true
	if jangka > 0:
		var senarai: Array = _pool_klik()
		var pemain: AudioStreamPlayer = null
		if not senarai.is_empty():
			pemain = senarai[posmod(_gil_klik() - 1, senarai.size())] as AudioStreamPlayer
		var aras: float = float(Sfx.call("isipadu_terlaras", "klik", -8.0))
		semak_aras = pemain != null and pemain.stream != null \
			and is_equal_approx(pemain.volume_db, aras)
	_semak(delta == jangka and semak_aras,
		"%s (klik=%d/%d, aras sama=%s)" % [label, delta, jangka, str(semak_aras)])


func _jalan() -> void:
	await _tunggu(60)
	var inv := get_node("/root/InventoryManager")
	var inv_asal: Array = inv.senarai_barang.duplicate(true)
	var net_aktif: bool = bool(NetworkManager.aktif)
	var net_ready: bool = bool(NetworkManager.is_ready)
	var net_server: bool = bool(NetworkManager.mod_server)
	var net_user: String = str(NetworkManager.user_id)

	await _uji_sp(inv)
	await _uji_mp(inv)

	NetworkManager.aktif = net_aktif
	NetworkManager.is_ready = net_ready
	NetworkManager.mod_server = net_server
	NetworkManager.user_id = net_user
	inv.senarai_barang = inv_asal
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _sedia_inv(inv: Node) -> void:
	inv.senarai_barang.clear()
	inv.tambah_item({"id": ID_ORE, "nama": "Basic Iron Ore", "kuantiti": 4}, true)


func _uji_sp(inv: Node) -> void:
	_sedia_inv(inv)
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	var stor: Node2D = STORAGE.instantiate()
	add_child(stor)
	await _tunggu(40)
	stor.call("pakai_keadaan_storan", [{"id": ID_STEEL, "nama": "Steel", "kuantiti": 2}])
	await _tunggu(20)

	var g := _gil_klik()
	stor.call("_pindah_satu", stor.call("_cari_entri", ID_STEEL), true)
	_semak_klik(g, 1, "SP1: _pindah_satu storage->beg main klik -8 dB")

	g = _gil_klik()
	stor.call("_pindah_satu", {"id": ID_ORE, "nama": "Basic Iron Ore"}, false)
	_semak_klik(g, 1, "SP2: _pindah_satu beg->storage main klik -8 dB")

	g = _gil_klik()
	stor.call("_simpan", {"id": ID_ORE, "kuantiti": 1})
	_semak_klik(g, 1, "SP3: _simpan main klik -8 dB")

	g = _gil_klik()
	stor.call("_ambil", {"id": ID_STEEL})
	_semak_klik(g, 1, "SP4: _ambil main klik -8 dB")

	stor.queue_free()
	await _tunggu(40)
	inv.senarai_barang.clear()


func _uji_mp(inv: Node) -> void:
	_sedia_inv(inv)
	NetworkManager.aktif = true
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var stor: Node2D = STORAGE.instantiate()
	stor.set_meta("server_spawned", true)
	add_child(stor)
	await _tunggu(40)
	_semak(bool(stor.call("_pelanggan_multiplayer")), "MP1: storage dalam mod klien MP")
	stor.call("pakai_keadaan_storan", [{"id": ID_STEEL, "nama": "Steel", "kuantiti": 2}])
	await _tunggu(20)

	var g := _gil_klik()
	stor.call("_pindah_satu", {"id": ID_STEEL}, true)
	_semak_klik(g, 1, "MP2: _pindah_satu storage->beg main klik yang sama macam SP")

	g = _gil_klik()
	stor.call("_pindah_satu", {"id": ID_ORE}, false)
	_semak_klik(g, 1, "MP3: _pindah_satu beg->storage main klik yang sama macam SP")

	g = _gil_klik()
	stor.call("_pindah_satu", {"id": ""}, true)
	_semak_klik(g, 0, "MP4: _pindah_satu id kosong tidak main bunyi")

	g = _gil_klik()
	stor.call("_simpan", {"id": ID_ORE, "kuantiti": 1})
	_semak_klik(g, 1, "MP5: _simpan main klik yang sama macam SP")

	g = _gil_klik()
	stor.call("_ambil", {"id": ID_STEEL, "kuantiti": 2})
	_semak_klik(g, 1, "MP6: _ambil main klik yang sama macam SP")

	g = _gil_klik()
	stor.call("_naik_semua")
	_semak_klik(g, 1, "MP7: _naik_semua main klik yang sama macam SP")

	g = _gil_klik()
	stor.call("_turun_semua")
	_semak_klik(g, 1, "MP8: _turun_semua main klik yang sama macam SP")

	# Item non-stack (drag) juga guna laluan dan bunyi yang sama.
	g = _gil_klik()
	stor.call("_simpan", {"id": "drone_ringan", "kuantiti": 1}, true)
	_semak_klik(g, 1, "MP9: _simpan drag non-stack main klik")

	# Tiada item untuk dipindah: jangan main bunyi.
	var inv_kosong: Array = inv.senarai_barang.duplicate(true)
	inv.senarai_barang.clear()
	g = _gil_klik()
	stor.call("_naik_semua")
	_semak_klik(g, 0, "MP10: _naik_semua tanpa item tidak main bunyi")
	stor.call("pakai_keadaan_storan", [])
	await _tunggu(20)
	g = _gil_klik()
	stor.call("_turun_semua")
	_semak_klik(g, 0, "MP11: _turun_semua tanpa item tidak main bunyi")
	inv.senarai_barang = inv_kosong

	# Klien MP tidak mengubah data tempatan (server tetap authoritatif).
	stor.call("pakai_keadaan_storan", [{"id": ID_STEEL, "nama": "Steel", "kuantiti": 2}])
	await _tunggu(20)
	_semak(int(stor.call("bilangan_storan", ID_STEEL)) == 2
			and int(inv.bilangan_item(ID_ORE)) == 4,
		"MP12: data tempatan tidak berubah oleh bunyi/laluan MP")

	stor.queue_free()
	await _tunggu(40)
	inv.senarai_barang.clear()
