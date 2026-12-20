extends Node2D

## Ujian MP sebenar: pemain bukan pemilik boleh lihat kad upgrade dan
## meng-upgrade kapal orang lain serta kapal tanpa pemilik dalam Space Factory.
## Server ujian 8899, data /tmp. Fixture (lihat README ujian):
## - pemain: bukanpemilik@shootingstar.test (Steel/Silica/Ice 200 setiap satu)
## - kilang di (1000,1000), (1150,1000), (1300,1000), (1450,1000), (1600,1000)
## - kapal 1: Small Ship milik pemilik@shootingstar.test (kerosakan Lv5 max)
## - kapal 2: Small Ship tanpa pemilik ""
## - kapal 3: Mining Ship milik pemilik@shootingstar.test
## - kapal 4: Small Ship rosak milik pemilik@shootingstar.test
## - kapal 5 & 6: dua Small Ship dalam kilang yang sama (uji syarat satu kapal)
## - pemain miskin@shootingstar.test: inventori kosong (uji bahan kurang)

var URL := "ws://127.0.0.1:8899"
var EMAIL := "bukanpemilik@shootingstar.test"
var EMAIL_MISKIN := "miskin@shootingstar.test"
var lulus: bool = true
var _init: bool = false
var _kesan: Array = []
var _ws_m: WebSocketPeer = null
var _init_m: bool = false
var _kesan_m: Array = []
var _kapal_m: Dictionary = {}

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

func _on_kesan(d: Dictionary) -> void:
	var k := str(d.get("kesan", ""))
	if k == "kapal_upgrade_siap" or k == "kapal_upgrade_ralat":
		_kesan.append(d)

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

func _klik(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)

func _nama_kad(senarai: Array) -> Array:
	var hasil: Array = []
	for kad in senarai:
		hasil.append(str((kad["nama"] as Label).text))
	return hasil

func _panel_visible(senarai: Array) -> int:
	var n: int = 0
	for kad in senarai:
		if (kad["panel"] as Control).visible:
			n += 1
	return n

func _buka_tab_upgrade(kilang: Node) -> void:
	kilang.call("_buka_menu")
	await _tunggu(200)
	(kilang.get("_butang_tab")[2] as Button).pressed.emit()
	await _tunggu(300)

func _tutup_kilang(kilang: Node) -> void:
	kilang.call("_tutup_menu")
	await _tunggu(120)

func _dekatkan_pemain(local: Node2D, kapal: Node2D) -> void:
	if local == null or kapal == null or not is_instance_valid(local) or not is_instance_valid(kapal):
		return
	local.global_position = kapal.global_position + Vector2(0.0, 32.0)
	if local is CharacterBody2D:
		(local as CharacterBody2D).velocity = Vector2.ZERO
	await _tunggu(350)

func _upgrade_kad(kilang: Node, kad_senarai: Array, indeks: int) -> void:
	var kad: PanelContainer = kad_senarai[indeks]["panel"]
	_klik(kad)
	await _tunggu(180)
	var butang: Button = kilang.get("_butang_craft")
	butang.pressed.emit()
	await _tunggu(180)
	var sah: Control = kilang.get("_popup_pengesahan")
	_semak(sah != null and sah.visible, "popup pengesahan keluar untuk kad %d" % indeks)
	(kilang.get("_butang_sah_pengesahan") as Button).pressed.emit()
	await _tunggu(350)

func _ke_ws_miskin() -> bool:
	_ws_m = WebSocketPeer.new()
	_ws_m.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws_m.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_ws_m.poll()
		await get_tree().process_frame
	if _ws_m.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	_ws_m.send_text(JSON.stringify({"type": "pong"}))
	_ws_m.send_text(JSON.stringify({"type": "join", "email": EMAIL_MISKIN, "name": "Miskin"}))
	akhir = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and not _init_m:
		_proses_miskin()
		await get_tree().process_frame
	if not _init_m:
		return false
	_ws_m.send_text(JSON.stringify({"type": "pos", "x": 1000.0, "y": 1032.0}))
	await _tunggu(200)
	return true

func _proses_miskin() -> void:
	if _ws_m == null:
		return
	_ws_m.poll()
	while _ws_m.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws_m.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws_m.send_text(JSON.stringify({"type": "pong"}))
			continue
		if jenis == "init":
			_init_m = true
		elif jenis == "kesan":
			var k := str(d.get("kesan", ""))
			if k == "kapal_upgrade_siap" or k == "kapal_upgrade_ralat":
				_kesan_m.append(d)
		elif jenis == "kapal":
			_kapal_m = d

func _tunggu_miskin(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_miskin()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _ada_kesan(kesan: String, mengandungi: String, sejak: int = 0) -> Dictionary:
	for i in range(sejak, _kesan.size()):
		var d: Dictionary = _kesan[i]
		if str(d.get("kesan", "")) == kesan \
				and (mengandungi == "" or str(d.get("mesej", "")).contains(mengandungi)):
			return d
	return {}

func _jalan() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.kesan_update.connect(_on_kesan)
	NetworkManager.connect_server(URL, EMAIL, "BukanPemilik")
	var dapat := await _tunggu_sehingga(8000, func(): return _init)
	_semak(dapat, "mp0: klien bukan pemilik bersambung ke server 8899 dan terima init")
	if not dapat:
		_selesai()
		return
	_semak(NetworkManager.email == EMAIL, "mp1: email=%s" % NetworkManager.email)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	var local: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			local = p
			break
	_semak(local != null, "mp2: pemain tempatan wujud")
	var ada := await _tunggu_sehingga(6000, func(): return _cari_kapal(1) != null and _cari_kapal(2) != null \
		and _cari_kapal(3) != null and _cari_kapal(4) != null \
		and _cari_kapal(5) != null and _cari_kapal(6) != null \
		and _cari_kilang(Vector2(1000, 1000)) != null and _cari_kilang(Vector2(1150, 1000)) != null \
		and _cari_kilang(Vector2(1300, 1000)) != null and _cari_kilang(Vector2(1450, 1000)) != null \
		and _cari_kilang(Vector2(1600, 1000)) != null)
	if not ada:
		_semak(false, "mp3: semua kilang dan kapal fixture dimuatkan klien")
		_selesai()
		return
	_semak(true, "mp3: semua kilang dan kapal fixture dimuatkan klien")
	await _tunggu(400)
	var kapal1 := _cari_kapal(1)
	var kapal2 := _cari_kapal(2)
	var kapal3 := _cari_kapal(3)
	var kapal4 := _cari_kapal(4)
	var kapal5 := _cari_kapal(5)
	var kilang1 := _cari_kilang(Vector2(1000, 1000))
	var kilang2 := _cari_kilang(Vector2(1150, 1000))
	var kilang3 := _cari_kilang(Vector2(1300, 1000))
	var kilang4 := _cari_kilang(Vector2(1450, 1000))
	var kilang5 := _cari_kilang(Vector2(1600, 1000))
	var inv := get_node("/root/InventoryManager")
	await _tunggu_sehingga(3000, func(): return inv.bilangan_item("item_0009") >= 200)
	_semak(inv.bilangan_item("item_0009") == 200 and inv.bilangan_item("item_0003") == 200 \
		and inv.bilangan_item("item_0002") == 200,
		"mp4: inventori bukan pemain disegerakkan (Steel %d, Silica %d, Ice %d)"
		% [inv.bilangan_item("item_0009"), inv.bilangan_item("item_0003"), inv.bilangan_item("item_0002")])

	# A) Kapal kecil milik orang lain: 4 kad keluar dan upgrade berjaya.
	await _dekatkan_pemain(local, kapal1)
	await _buka_tab_upgrade(kilang1)
	var kad_u: Array = kilang1.get("_kad_upgrade_senarai")
	var kad_k: Array = kilang1.get("_kad_upgrade_kecil_senarai")
	_semak(str(kapal1.call("pemilik_kapal")) == "pemilik@shootingstar.test",
		"mp5: kapal 1 milik pemilik@shootingstar.test, klien ialah bukanpemilik")
	_semak(kilang1.get("_kapal_repair") == kapal1,
		"mp6: kad Repair masih detect kapal orang lain (tidak diubah)")
	_semak(kilang1.get("_kapal_upgrade") == kapal1 and str(kilang1.get("_mod_upgrade")) == "kecil" \
		and kad_k.size() == 4 and _panel_visible(kad_k) == 4 and _panel_visible(kad_u) == 0 \
		and _nama_kad(kad_k) == ["Energy Capacity", "Engine Speed", "Railgun Damage", "Hull HP"],
		"mp7: bukan pemilik nampak 4 kad upgrade kapal orang lain")
	# Kad Railgun Damage sudah Lv5/5 (max).
	var status_max: Label = kad_k[2]["status"]
	var level_max: Label = kad_k[2]["level"]
	_semak(level_max.text == "Lv 5/5" and status_max.text == "Max Level",
		"mp8: kad Railgun Damage papar Lv 5/5 Max Level (%s, %s)" % [level_max.text, status_max.text])
	var _sejak := _kesan.size()
	await _upgrade_kad(kilang1, kad_k, 0)
	var ok1 := await _tunggu_sehingga(5000, func(): return int(kapal1.call("level_upgrade", "tenaga")) == 1)
	_semak(ok1 and int(kapal1.call("level_upgrade", "tenaga")) == 1,
		"mp9: bukan pemilik berjaya upgrade Energy Capacity kapal orang lain ke Lv 1")
	_semak(not _ada_kesan("kapal_upgrade_siap", "Energy Capacity upgraded to Lv 1", _sejak).is_empty(),
		"mp10: klien terima kapal_upgrade_siap daripada server")
	await _tunggu_sehingga(3000, func(): return inv.bilangan_item("item_0009") == 188)
	_semak(inv.bilangan_item("item_0009") == 188 and inv.bilangan_item("item_0003") == 192 \
		and inv.bilangan_item("item_0002") == 197,
		"mp11: bahan bukan pemilik ditolak dari inventori sendiri (Steel %d, Silica %d, Ice %d)"
		% [inv.bilangan_item("item_0009"), inv.bilangan_item("item_0003"), inv.bilangan_item("item_0002")])
	_semak(str(kapal1.call("pemilik_kapal")) == "pemilik@shootingstar.test",
		"mp12: pemilik kapal tidak berubah selepas upgrade")

	# B) Kapal tanpa pemilik kosong: 4 kad dan upgrade berjaya.
	await _tutup_kilang(kilang1)
	await _dekatkan_pemain(local, kapal2)
	await _buka_tab_upgrade(kilang2)
	var kad_k2: Array = kilang2.get("_kad_upgrade_kecil_senarai")
	_semak(str(kapal2.call("pemilik_kapal")) == "",
		"mp13: kapal 2 ialah kapal tanpa pemilik (pemilik kosong)")
	_semak(kilang2.get("_kapal_upgrade") == kapal2 and _panel_visible(kad_k2) == 4,
		"mp14: kapal tanpa pemilik -> 4 kad upgrade keluar")
	var _sejak2 := _kesan.size()
	await _upgrade_kad(kilang2, kad_k2, 1)
	var ok2 := await _tunggu_sehingga(5000, func(): return int(kapal2.call("level_upgrade", "kelajuan")) == 1)
	_semak(ok2 and int(kapal2.call("level_upgrade", "kelajuan")) == 1,
		"mp15: bukan pemilik berjaya upgrade Engine Speed kapal tanpa pemilik ke Lv 1")
	_semak(not _ada_kesan("kapal_upgrade_siap", "Engine Speed upgraded to Lv 1", _sejak2).is_empty(),
		"mp16: klien terima kapal_upgrade_siap untuk kapal tanpa pemilik")

	# C) Mining Ship kekal: kad Mining dan upgrade berfungsi.
	await _tutup_kilang(kilang2)
	await _dekatkan_pemain(local, kapal3)
	await _buka_tab_upgrade(kilang3)
	var kad_u3: Array = kilang3.get("_kad_upgrade_senarai")
	var kad_k3: Array = kilang3.get("_kad_upgrade_kecil_senarai")
	_semak(kilang3.get("_kapal_upgrade") == kapal3 and str(kilang3.get("_mod_upgrade")) == "lombong" \
		and kad_u3.size() == 5 and _panel_visible(kad_u3) == 4 and _panel_visible(kad_k3) == 0,
		"mp17: Mining Ship kekal -> 5 kad upgrade Mining (halaman 1: %d kad)" % _panel_visible(kad_u3))
	var _sejak3 := _kesan.size()
	await _upgrade_kad(kilang3, kad_u3, 0)
	var ok3 := await _tunggu_sehingga(5000, func(): return int(kapal3.call("level_upgrade", "gerudi")) == 1)
	_semak(ok3 and int(kapal3.call("level_upgrade", "gerudi")) == 1,
		"mp18: bukan pemilik berjaya upgrade Reinforced Drill Mining Ship ke Lv 1")
	_semak(not _ada_kesan("kapal_upgrade_siap", "", _sejak3).is_empty() \
		or int(kapal3.call("level_upgrade", "gerudi")) == 1,
		"mp19: upgrade Mining Ship disahkan server")

	# D) Level max masih ditolak server.
	await _tutup_kilang(kilang3)
	await _dekatkan_pemain(local, kapal1)
	await _buka_tab_upgrade(kilang1)
	var _sejak4 := _kesan.size()
	_klik(kad_k[2]["panel"])
	await _tunggu(180)
	var butang1: Button = kilang1.get("_butang_craft")
	_semak(butang1.disabled and butang1.tooltip_text.contains("maximum level"),
		"mp20: kad max level -> butang Upgrade mati dan tooltip max level")
	NetworkManager.send({"type": "kapal_upgrade", "kapal": 1, "upgrade": "kerosakan"})
	var ralat_max := await _tunggu_sehingga(3000, func(): return not _ada_kesan("kapal_upgrade_ralat", "Maximum level reached", _sejak4).is_empty())
	_semak(ralat_max and int(kapal1.call("level_upgrade", "kerosakan")) == 5,
		"mp21: server tolak level max walaupun pemain bukan pemilik (Lv kekal 5)")

	# E) Kapal rosak masih ditolak server (syarat lain kekal).
	await _dekatkan_pemain(local, kapal4)
	var _sejak5 := _kesan.size()
	NetworkManager.send({"type": "kapal_upgrade", "kapal": 4, "upgrade": "tenaga"})
	var ralat_rosak := await _tunggu_sehingga(3000, func(): return not _ada_kesan("kapal_upgrade_ralat", "Ship is damaged", _sejak5).is_empty())
	_semak(ralat_rosak and int(kapal4.call("level_upgrade", "tenaga")) == 0 \
		and bool(kapal4.get("_rosak")),
		"mp22: server tolak upgrade kapal rosak (Lv kekal 0)")

	# F) Dua kapal dalam satu kilang masih tiada kad upgrade / ditolak server.
	await _tutup_kilang(kilang1)
	await _dekatkan_pemain(local, kapal5)
	await _buka_tab_upgrade(kilang5)
	var kad_k5: Array = kilang5.get("_kad_upgrade_kecil_senarai")
	var kad_u5: Array = kilang5.get("_kad_upgrade_senarai")
	_semak(kilang5.get("_kapal_upgrade") == null and str(kilang5.get("_mod_upgrade")) == "" \
		and _panel_visible(kad_k5) == 0 and _panel_visible(kad_u5) == 0,
		"mp23: dua kapal dalam kilang -> tiada kad upgrade (syarat satu kapal kekal)")
	var _sejak6 := _kesan.size()
	NetworkManager.send({"type": "kapal_upgrade", "kapal": 5, "upgrade": "tenaga"})
	var ralat_kapal2 := await _tunggu_sehingga(3000, func(): return not _ada_kesan("kapal_upgrade_ralat", "Only one ship", _sejak6).is_empty())
	_semak(ralat_kapal2 and int(kapal5.call("level_upgrade", "tenaga")) == 0,
		"mp24: server tolak upgrade bila dua kapal dalam kilang (Lv kekal 0)")

	# G) Bahan kurang dari pemain lain masih ditolak server.
	await _tutup_kilang(kilang5)
	_semak(await _ke_ws_miskin(), "mp25: klien miskin (inventori kosong) bersambung ke server")
	_sejak = _kesan_m.size()
	_ws_m.send_text(JSON.stringify({"type": "kapal_upgrade", "kapal": 1, "upgrade": "kelajuan"}))
	var ralat_bahan := await _tunggu_miskin(3000, func(): return not _ada_kesan_m("kapal_upgrade_ralat", "Not enough materials").is_empty())
	_semak(ralat_bahan, "mp26: server tolak upgrade kerana bahan kurang (%s)"
		% (str(_ada_kesan_m("kapal_upgrade_ralat", "Not enough materials").get("mesej", ""))))
	# Kapal 1 level kelajuan kekal 0 pada snapshot server.
	_ws_m.send_text(JSON.stringify({"type": "pos", "x": 1000.0, "y": 1032.0}))
	await _tunggu_miskin(250, func(): return false)
	var kapal1_srv := {}
	for k in _kapal_m.get("kapal", []):
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == 1:
			kapal1_srv = k
			break
	_semak(not kapal1_srv.is_empty() and int((kapal1_srv.get("upgrade", {}) as Dictionary).get("kelajuan", 0)) == 0 \
		and str(kapal1_srv.get("pemilik", "")) == "pemilik@shootingstar.test",
		"mp27: snapshot server kekal kelajuan Lv 0 dan pemilik asal tidak berubah")
	if _ws_m != null:
		_ws_m.close()
	NetworkManager.putuskan()
	_selesai()

func _ada_kesan_m(kesan: String, mengandungi: String) -> Dictionary:
	for d in _kesan_m:
		if typeof(d) == TYPE_DICTIONARY and str(d.get("kesan", "")) == kesan \
				and (mengandungi == "" or str(d.get("mesej", "")).contains(mengandungi)):
			return d
	return {}

func _selesai() -> void:
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
