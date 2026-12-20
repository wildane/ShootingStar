extends Node2D

## Ujian MP sebenar (server 8899, data /tmp): amaran satu kapal di Space
## Factory mesti keluar dan hilang sendiri, tidak dilanjutkan oleh pesanan
## server berulang/lewat, dan padam bila keluar kapal, jauh, atau panel UI.

var URL := "ws://127.0.0.1:8899"
var EMAIL := "amaran@shootingstar.test"
var MESEJ := "Only one ship can be inside the Space Factory."
var lulus: bool = true
var _init: bool = false
var _kilang: Node2D = null
var _kapal1: Node2D = null
var _kapal2: Node2D = null
var _local: Node2D = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _on_init(_d) -> void:
	_init = true

func _cari_kapal(id_srv: int) -> Node2D:
	for k in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(k) and k is Node2D and int(k.get_meta("id_server", 0)) == id_srv:
			return k as Node2D
	return null

func _cari_kilang(pos: Vector2) -> Node2D:
	for k in get_tree().get_nodes_in_group("SpaceFactory"):
		if is_instance_valid(k) and k is Node2D and bool(k.get_meta("server_spawned", false)) \
				and (k as Node2D).global_position.distance_to(pos) <= 8.0:
			return k as Node2D
	return null

func _ada_amaran() -> bool:
	if _kilang == null or not is_instance_valid(_kilang):
		return false
	var kotak = _kilang.get("_kotak_pesan")
	var label = _kilang.get("_pesan")
	return kotak != null and label != null and kotak.visible and str(label.text) == MESEJ

func _dekatkan_dan_naik(kapal: Node2D) -> bool:
	if _local == null or kapal == null:
		return false
	_local.global_position = kapal.global_position + Vector2(0.0, 32.0)
	if _local is CharacterBody2D:
		(_local as CharacterBody2D).velocity = Vector2.ZERO
	await _tunggu(450)
	NetworkManager.send({"type": "kapal_naik", "id": int(kapal.get_meta("id_server", 0))})
	return await _tunggu_sehingga(3000, func(): return bool(kapal.call("dipandu")))

func _turun_kapal() -> void:
	NetworkManager.send({"type": "kapal_keluar"})
	await _tunggu_sehingga(2000, func(): return _local != null and not _local.is_in_group("DalamKapal") \
		and not bool(_local.get_meta("dalam_kapal", false)))
	await _tunggu(200)

func _tambah_cubaan_server() -> bool:
	# Kapal keluar jauh dahulu -> server buang cubaan lama, kilang kosongkan zon.
	_kapal2.global_position = Vector2(1000.0, 1200.0)
	await _tunggu(300)
	# Masukkan ke dalam kilang penuh -> server tolak kapal_pos dan hantar amaran.
	_kapal2.global_position = Vector2(1000.0, 1020.0)
	return await _tunggu_sehingga(2000, func(): return _ada_amaran())

func _tambah_cubaan_pintu() -> bool:
	_kapal2.global_position = Vector2(1000.0, 1200.0)
	await _tunggu(300)
	_kapal2.global_position = Vector2(1000.0, 1070.0)
	return await _tunggu_sehingga(1500, func(): return _ada_amaran())

func _jalan() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "Amaran")
	var dapat := await _tunggu_sehingga(8000, func(): return _init)
	_semak(dapat, "mp0: klien bersambung ke server ujian 8899 dan terima init")
	if not dapat:
		_selesai()
		return
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			_local = p as Node2D
			break
	_semak(_local != null, "mp1: pemain tempatan wujud")
	var ada := await _tunggu_sehingga(6000, func(): return _cari_kapal(1) != null \
		and _cari_kapal(2) != null and _cari_kilang(Vector2(1000, 1000)) != null)
	if not ada:
		_semak(false, "mp2: kilang dan dua kapal fixture dimuatkan klien")
		_selesai()
		return
	_semak(true, "mp2: kilang dan dua kapal fixture dimuatkan klien")
	await _tunggu(400)
	_kapal1 = _cari_kapal(1)
	_kapal2 = _cari_kapal(2)
	_kilang = _cari_kilang(Vector2(1000, 1000))
	if _kapal1 == null or _kapal2 == null or _kilang == null:
		_semak(false, "mp3: node kilang/kapal wujud")
		_selesai()
		return

	# Naik kapal kedua; kapal pertama berada di dalam kilang.
	var naik := await _dekatkan_dan_naik(_kapal2)
	_semak(naik, "mp3: pemain menaiki kapal kedua")

	# 1) Bawa kapal kedua ke pintu (di luar dewan tetapi dalam zon amaran).
	# Amaran keluar dan hilang sendiri walaupun kapal kekal di pintu.
	_kapal2.global_position = Vector2(1000.0, 1070.0)
	var dekat_pintu := await _tunggu_sehingga(1500, func(): return _ada_amaran())
	_semak(dekat_pintu, "mp4: amaran keluar bila kapal kedua dekat pintu kilang penuh")
	await _tunggu(3100)
	_semak(not _ada_amaran(), "mp5: amaran hilang sendiri (~2.5s) walaupun kapal masih dekat pintu")

	# 2) Amaran daripada server (kapal kedua ditolak masuk ke dalam kilang).
	_semak(await _tambah_cubaan_server(), "mp6: amaran server keluar untuk cubaan masuk kapal kedua")
	# Pesanan lewat/berulang yang sama tidak boleh melanjutkan atau melonggok.
	var gen_awal: int = int(_kilang.get("_gen_pesan"))
	for i in 6:
		_kilang.call("factory_ralat", MESEJ)
		await _tunggu(450)
	_semak(int(_kilang.get("_gen_pesan")) == gen_awal and not _ada_amaran(),
		"mp7: amaran server berulang/lewat tidak dilanjutkan dan sudah hilang")

	# 3) Cubaan server baharu, kemudian keluar kapal -> amaran terus dibersihkan.
	_semak(await _tambah_cubaan_server(), "mp8: cubaan server kedua tunjuk amaran semula")
	await _turun_kapal()
	_semak(not _ada_amaran(), "mp9: keluar kapal padam amaran")

	# 4) Naik semula: amaran dekat pintu, buka panel Player Inventory -> padam.
	await _tunggu(300)
	naik = await _dekatkan_dan_naik(_kapal2)
	_semak(naik, "mp10: pemain menaiki kapal kedua semula")
	_semak(await _tambah_cubaan_pintu(), "mp11: amaran dekat pintu keluar untuk ujian panel")
	var ui_inv: Control = null
	for nod in get_tree().get_nodes_in_group("UI_Dunia"):
		if is_instance_valid(nod) and nod is Control and nod.has_method("show_inventory"):
			ui_inv = nod as Control
			break
	if ui_inv != null:
		ui_inv.call("show_inventory")
		await _tunggu(200)
		_semak(ui_inv.visible and not _ada_amaran(),
			"mp12: panel Player Inventory dibuka -> amaran tidak kekal")
		ui_inv.visible = false
		await _tunggu(150)
	else:
		_semak(false, "mp12: panel Player Inventory dijumpai dalam level_3")

	# 5) Amaran dekat pintu, kemudian bawa kapal/pemain jauh -> padam dan tiada
	# amaran lama selepas itu.
	_semak(await _tambah_cubaan_pintu(), "mp13: amaran keluar sebelum ujian pergi jauh")
	_kapal2.global_position = Vector2(1000.0, 1320.0)
	await _tunggu(250)
	_semak(not _ada_amaran(), "mp14: kapal/pemain pergi jauh padam amaran")
	await _turun_kapal()
	_semak(not _ada_amaran(), "mp15: tiada amaran tinggal selepas tinggal kapal dan pergi jauh")
	NetworkManager.putuskan()
	_selesai()

func _selesai() -> void:
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
