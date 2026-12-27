extends Node2D

## Ujian headless: pemetaan OS/protokol, skrin sambungan, dan klien ENet
## (UDP) ke server ENet. Jalankan bersama server ujian:
## godot --headless --path . res://server/server.tscn -- --port=8899 --enet-port=8898
## godot --headless --path . res://tests/test_enet_multiplayer.tscn -- --enet-url=udp://127.0.0.1:8898

const KILANG_MENU := "res://scene/main_menu/main_menu.tscn"

var lulus: bool = true
var _url := "udp://127.0.0.1:8898"
var _jenis_dijangka := "enet"
var _email := "enet.uji@shootingstar.test"
var _init_diterima: bool = false
var _snapshot_diterima: bool = false
var _world_terakhir: Dictionary = {}
var _inventori_terakhir: Array = []
var _inventori_berubah: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--enet-url=") or arg.begins_with("--url="):
			if arg.begins_with("--enet-url="):
				_url = arg.trim_prefix("--enet-url=")
			else:
				_url = arg.trim_prefix("--url=")
		elif arg.begins_with("--email="):
			_email = arg.trim_prefix("--email=")
	_jenis_dijangka = NetworkManager.pengangkutan_dari_url(_url)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(data: Dictionary) -> void:
	_init_diterima = true
	var inv = data.get("inventori", [])
	if typeof(inv) == TYPE_ARRAY:
		_inventori_terakhir = (inv as Array).duplicate(true)

func _on_world(players: Dictionary) -> void:
	_world_terakhir = players

func _on_snapshot(_data: Dictionary) -> void:
	_snapshot_diterima = true

func _on_inventori(data: Dictionary) -> void:
	if typeof(data.get("items", [])) == TYPE_ARRAY:
		_inventori_terakhir = (data["items"] as Array).duplicate(true)
		_inventori_berubah = true

func _bilangan_item(id_item: String) -> int:
	var jumlah := 0
	for e in _inventori_terakhir:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			jumlah += int(e.get("kuantiti", 0))
	return jumlah

func _sambung_enet() -> bool:
	_init_diterima = false
	_inventori_berubah = false
	_snapshot_diterima = false
	_world_terakhir = {}
	if not NetworkManager.inventori_update.is_connected(_on_inventori):
		NetworkManager.inventori_update.connect(_on_inventori)
	if not NetworkManager.snapshot_binaan_update.is_connected(_on_snapshot):
		NetworkManager.snapshot_binaan_update.connect(_on_snapshot)
	var ralat := NetworkManager.connect_server(_url, _email, "EnetUji")
	if ralat != OK:
		return false
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and not _init_diterima:
		await get_tree().process_frame
	return _init_diterima and NetworkManager.user_id != ""

func _lepas_signal() -> void:
	if NetworkManager.inventori_update.is_connected(_on_inventori):
		NetworkManager.inventori_update.disconnect(_on_inventori)
	if NetworkManager.snapshot_binaan_update.is_connected(_on_snapshot):
		NetworkManager.snapshot_binaan_update.disconnect(_on_snapshot)

func _jalan() -> void:
	# 1) Pemetaan OS -> protokol dan label skrin.
	_semak(NetworkManager.protokol_untuk_os("iOS") == "ENet"
		and NetworkManager.label_os_protokol("iOS") == "iOS - ENet",
		"iOS -> ENet (label %s)" % NetworkManager.label_os_protokol("iOS"))
	_semak(NetworkManager.protokol_untuk_os("Android") == "ENet"
		and NetworkManager.label_os_protokol("Android") == "Android - ENet",
		"Android -> ENet (label %s)" % NetworkManager.label_os_protokol("Android"))
	_semak(NetworkManager.protokol_untuk_os("PC") == "ENet"
		and NetworkManager.label_os_protokol("PC") == "PC - ENet",
		"PC -> ENet (label %s)" % NetworkManager.label_os_protokol("PC"))
	_semak(NetworkManager.protokol_untuk_os("Web") == "WSS"
		and NetworkManager.label_os_protokol("Web") == "Web - WSS",
		"Web -> WSS (label %s)" % NetworkManager.label_os_protokol("Web"))
	_semak(NetworkManager.url_untuk_os("iOS") == "udp://shootingstar.ddns.net:7777"
		and NetworkManager.url_untuk_os("Web") == "wss://shootingstar.ddns.net",
		"alamat lalai ENet UDP 7777 dan WSS port 443 tertanam dalam klien")

	# 2) Skrin sambungan: label OS/protokol, hanya email, tiada medan nama/alamat.
	var menu = load(KILANG_MENU).instantiate()
	add_child(menu)
	await get_tree().process_frame
	var butang_mp: Button = menu.get_node_or_null("UIRoot/HalamanMenu/PanelLatar/Kotak/Multiplayer")
	if butang_mp != null:
		butang_mp.pressed.emit()
		await get_tree().process_frame
	var halaman: Control = menu.get_node_or_null("UIRoot/HalamanMultiplayer")
	var label_protokol: Label = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/LabelProtokol")
	var label_nama = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/LabelNama")
	var input_nama = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama")
	var input_email: LineEdit = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail")
	var input_alamat = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/InputAlamat")
	var butang_sambung: Button = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/Sambung")
	var butang_kembali: Button = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel/Isi/Kembali")
	_semak(halaman != null and halaman.visible and label_protokol != null
		and label_protokol.text == NetworkManager.label_os_protokol(),
		"skrin Multiplayer tunjuk label OS/protokol (%s)" % (label_protokol.text if label_protokol != null else "tiada"))
	_semak(label_nama == null and input_nama == null
		and input_email != null and input_email.visible
		and input_alamat == null and butang_sambung != null and butang_sambung.text == "Connect"
		and butang_kembali != null and butang_kembali.text == "Back",
		"skrin hanya ada email, Connect dan Back; tiada medan nama/alamat/protokol")
	var panel: Control = menu.get_node_or_null("UIRoot/HalamanMultiplayer/Panel")
	if panel != null:
		var saiz: Vector2 = panel.size
		_semak(saiz.x <= 280.0 and saiz.y <= 480.0,
			"panel Multiplayer muat skrin 280 x 480 (%.0f x %.0f)" % [saiz.x, saiz.y])
	menu.queue_free()
	await get_tree().process_frame

	# 3) Sambung ENet ke server ujian di localhost.
	NetworkManager.world_update.connect(_on_world)
	NetworkManager.init_received.connect(_on_init)
	var berjaya := await _sambung_enet()
	_semak(berjaya and NetworkManager.pengangkutan == _jenis_dijangka,
		"klien %s bersambung ke %s, init diterima (id %s)" % [_jenis_dijangka, _url, NetworkManager.user_id])
	if not berjaya:
		_lepas_signal()
		print("LULUS=", lulus)
		get_tree().quit(0 if lulus else 1)
		return
	_semak(NetworkManager.seed_dunia != 0, "%s terima benih dunia (%d)" % [_jenis_dijangka, NetworkManager.seed_dunia])
	NetworkManager.aktif = true

	# Hantar posisi dan nama; server siarkan semula dalam world.
	NetworkManager.send({"type": "pos", "x": 123.5, "y": 234.5, "state": "angkasa", "rot_visual": 0.5})
	NetworkManager.send({"type": "nama", "nama": "EnetUji"})
	var akhir := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame
		if _world_terakhir.has(NetworkManager.user_id):
			var p = _world_terakhir[NetworkManager.user_id]
			if typeof(p) == TYPE_DICTIONARY and is_equal_approx(float(p.get("x", 0.0)), 123.5) \
					and is_equal_approx(float(p.get("y", 0.0)), 234.5):
				break
	var pemain_saya: Dictionary = _world_terakhir.get(NetworkManager.user_id, {})
	_semak(is_equal_approx(float(pemain_saya.get("x", 0.0)), 123.5)
		and is_equal_approx(float(pemain_saya.get("y", 0.0)), 234.5),
		"mesej pos melalui %s disiarkan semula (%.1f, %.1f)"
		% [_jenis_dijangka, float(pemain_saya.get("x", 0.0)), float(pemain_saya.get("y", 0.0))])

	# Minta snapshot binaan (mesej balas server melalui ENet).
	NetworkManager.send({"type": "minta_snapshot_binaan"})
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not _snapshot_diterima:
		await get_tree().process_frame
	_semak(_snapshot_diterima, "snapshot_binaan diterima melalui %s" % _jenis_dijangka)

	# Tindakan server-authoritative: buang 1 item inventori ujian.
	var awal := _bilangan_item("item_0001")
	_inventori_berubah = false
	NetworkManager.inventori_buang("item_0001", 1)
	akhir = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir and not _inventori_berubah:
		await get_tree().process_frame
	var selepas := _bilangan_item("item_0001")
	_semak(awal > 0 and selepas == awal - 1,
		"tindakan inventori_buang melalui %s ditolak server (%d -> %d)" % [_jenis_dijangka, awal, selepas])

	# Keluar dan sambung semula dengan email sama: lokasi tersimpan dipulihkan.
	NetworkManager.putuskan()
	await _tunggu(600)
	_semak(NetworkManager.socket == null and not NetworkManager.is_ready,
		"putuskan %s menutup sambungan klien" % _jenis_dijangka)
	var sambung_semula := await _sambung_enet()
	_semak(sambung_semula and NetworkManager.user_id != "",
		"klien %s boleh sambung semula selepas keluar (id %s)" % [_jenis_dijangka, NetworkManager.user_id])
	if sambung_semula:
		var pos: Dictionary = NetworkManager.pos_tersimpan
		_semak(is_equal_approx(float(pos.get("x", 0.0)), 123.5) \
			and is_equal_approx(float(pos.get("y", 0.0)), 234.5),
			"lokasi tersimpan dipulihkan selepas sambung semula %s (%s)" % [_jenis_dijangka, str(pos)])
	NetworkManager.putuskan()
	_lepas_signal()
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
