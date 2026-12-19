extends Node2D

## Ujian integrasi Part 10: klien sebenar A (level_3 + MultiplayerWorld) dan
## klien mentah B ke server ujian port 8899. Sahkan:
## - snapshot dunia bawa perisai dan cas pemain jauh; A papar glow/caj;
## - kesan kerosakan disiarkan kepada semua klien (A nampak perisai/kilat luka B);
## - butang railgun siar bunyi railgun_on/off dan snapshot bawa sudut menara;
## - kesan keluar/naik kapal dan kapal_keluar sampai kepada klien lain.

var URL := "ws://127.0.0.1:8899"
var lulus: bool = true
var _init: bool = false
var _ws_b: WebSocketPeer = null
var _simpan_b: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	NetworkManager.kesan_update.connect(_on_kesan_a)
	call_deferred("_jalan")


func _on_kesan_a(_d: Dictionary) -> void:
	pass


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if _ws_b != null:
			_proses_ws(_ws_b, _simpan_b)
		await get_tree().process_frame


func _proses_ws(ws: WebSocketPeer, simpan: Dictionary) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.poll()
	while ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		if jenis == "kesan":
			if not simpan.has("kesan_senarai"):
				simpan["kesan_senarai"] = []
			(simpan["kesan_senarai"] as Array).append(d)
		simpan[jenis] = d


func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws(_ws_b, _simpan_b)
		await get_tree().process_frame


func _pump_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws(_ws_b, _simpan_b)
		if syarat.call():
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _join_mentah(ws: WebSocketPeer, email: String) -> String:
	ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		ws.poll()
		await get_tree().process_frame
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Part10B"}))
	akhir = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < akhir:
		_proses_ws(ws, _simpan_b)
		if _simpan_b.has("init"):
			return str((_simpan_b["init"] as Dictionary).get("id", ""))
		await get_tree().process_frame
	return ""


func _on_init(_d) -> void:
	_init = true


func _sambung_klien(email: String) -> bool:
	_init = false
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, email, "Part10A")
	var akhir := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	if not _init:
		return false
	NetworkManager.aktif = true
	return NetworkManager.user_id != ""


func _ada_kesan_b(nama: String, syarat: Callable = Callable()) -> bool:
	var senarai = _simpan_b.get("kesan_senarai", [])
	if typeof(senarai) != TYPE_ARRAY:
		return false
	for d in senarai:
		if typeof(d) != TYPE_DICTIONARY or str(d.get("kesan", "")) != nama:
			continue
		if not syarat.is_valid() or bool(syarat.call(d)):
			return true
	return false


func _kapal_snapshot(id: int) -> Dictionary:
	var k = _simpan_b.get("kapal", {})
	if typeof(k) != TYPE_DICTIONARY:
		return {}
	var senarai = k.get("kapal", [])
	if typeof(senarai) != TYPE_ARRAY:
		return {}
	for item in senarai:
		if typeof(item) == TYPE_DICTIONARY and int(item.get("id", 0)) == id:
			return item
	return {}


func _pemain_world(id: String) -> Dictionary:
	var w = _simpan_b.get("world", {})
	if typeof(w) != TYPE_DICTIONARY:
		return {}
	var p = w.get("players", {})
	if typeof(p) != TYPE_DICTIONARY:
		return {}
	var d = p.get(id, {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _jalan() -> void:
	var ok := await _sambung_klien("part10.a@shootingstar.test")
	_semak(ok, "klien sebenar A bersambung dan terima init (id %s)" % NetworkManager.user_id)
	if not ok:
		_selesai()
		return
	var level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(level)
	await _tunggu(1200)
	var mw = level.get_node_or_null("MultiplayerWorld")
	_semak(mw != null, "MultiplayerWorld wujud pada klien A")
	if mw == null:
		_selesai()
		return
	var local: Node2D = null
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			local = p
			break
	if local == null:
		_semak(false, "pemain tempatan A wujud")
		_selesai()
		return
	local.set_physics_process(false)
	local.global_position = Vector2(180.0, 200.0)

	_ws_b = WebSocketPeer.new()
	var id_b := await _join_mentah(_ws_b, "part10.b@shootingstar.test")
	_semak(id_b != "", "klien mentah B join (id %s)" % id_b)
	if id_b == "":
		_selesai()
		return
	_pump(100)
	var inv_b = (_simpan_b.get("init", {}) as Dictionary).get("inventori", [])
	_semak(typeof(inv_b) == TYPE_ARRAY and _bilang_item(inv_b, "item_0014") == 2,
		"B dapat inventori dengan 2 Magnetic Shield dari salinan JSON ujian")

	# Hantar posisi B berhampiran A dan kapal kecil ujian id 90.
	_ws_b.send_text(JSON.stringify({
		"type": "pos", "x": 180.0, "y": 200.0, "state": "base",
		"rot": 0.0, "rot_visual": 0.0, "bergerak": false, "dalam_kapal": false,
	}))
	var dapat_world := await _pump_sehingga(4000, func(): return not _pemain_world(id_b).is_empty())
	_semak(dapat_world, "world snapshot mengandungi pemain B")
	var wb := _pemain_world(id_b)
	_semak(int(wb.get("perisai", -1)) == 2,
		"world snapshot bawa bilangan perisai B (perisai=%s)" % str(wb.get("perisai")))
	_semak(wb.has("cas"), "world snapshot bawa medan cas pemain")
	var dapat_kapal := await _pump_sehingga(4000, func(): return not _kapal_snapshot(90).is_empty())
	_semak(dapat_kapal, "kapal ujian id 90 hadir dalam snapshot kapal")

	# A nampak pemain jauh B dengan glow perisai daripada snapshot.
	var nod_b: Node2D = null
	var akhir := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < akhir:
		_proses_ws(_ws_b, _simpan_b)
		nod_b = (mw.get("_pemain_jauh") as Dictionary).get(id_b)
		if nod_b != null and is_instance_valid(nod_b):
			break
		await get_tree().process_frame
	_semak(nod_b != null and is_instance_valid(nod_b), "A spawn cermin pemain jauh B")
	var hc_b = nod_b.get_node_or_null("HealthComponent") if nod_b != null else null
	_semak(hc_b != null and bool(hc_b.get("guna_perisai_mp")) and bool(hc_b.perisai_sedia()),
		"10.1: glow perisai pemain jauh B aktif pada klien A")
	var glow_b = hc_b.get("_kesan_perisai") if hc_b != null else null
	_semak(glow_b != null and is_instance_valid(glow_b) and bool(glow_b.get("aktif")),
		"10.1: ShieldVisual B dicipta dan aktif pada klien A")
	var cas_b = nod_b.get_node_or_null("KesanCas") if nod_b != null else null
	_semak(cas_b != null and bool(cas_b.get("aktif")) == bool(wb.get("cas", false)),
		"10.1: keadaan KesanCas B pada A ikut medan cas server (%s)" % str(wb.get("cas")))

	# B diserang: perisai diserap, kemudian HP turun. A mesti nampak kesannya.
	_ws_b.send_text(JSON.stringify({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 1}))
	var shield1 := await _pump_sehingga(3000, func(): return _ada_kesan_b("kerosakan",
		func(d): return bool(d.get("perisai", false)) and int(d.get("baki_perisai", -1)) == 1))
	_semak(shield1, "server siar kesan perisai baki 1")
	_ws_b.send_text(JSON.stringify({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 1}))
	var shield0 := await _pump_sehingga(3000, func(): return _ada_kesan_b("kerosakan",
		func(d): return bool(d.get("perisai", false)) and int(d.get("baki_perisai", -1)) == 0))
	_semak(shield0, "server siar kesan perisai baki 0")
	await _tunggu(500)
	var wb2 := _pemain_world(id_b)
	var perisai_habis := int(wb2.get("perisai", -1)) == 0
	_semak(perisai_habis and hc_b != null and not bool(hc_b.perisai_sedia()),
		"10.1: selepas 2 serangan, perisai B habis dan glow A padam")
	_ws_b.send_text(JSON.stringify({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 2}))
	var luka := await _pump_sehingga(3000, func(): return _ada_kesan_b("kerosakan",
		func(d): return not bool(d.get("perisai", true)) and float(d.get("jumlah", 0.0)) == 2.0))
	_semak(luka, "server siar kesan luka HP pemain kepada semua klien")
	await _tunggu(250)
	_semak(hc_b != null and hc_b.get("active_hit_tween") != null,
		"10.1: klien A main kilat luka + DamageNumber pemain jauh B")

	# B naik kapal kecil id 90, uji bunyi railgun dan snapshot menara.
	_ws_b.send_text(JSON.stringify({"type": "kapal_naik", "id": 90}))
	var naik := await _pump_sehingga(3000,
		func(): return str(_kapal_snapshot(90).get("penunggang", "")) == id_b)
	_semak(naik, "B berjaya menaiki kapal kecil id 90 (semua jenis kapal terbuka)")
	_semak(_ada_kesan_b("kapal_naik"), "kesan kapal_naik disiarkan")
	var ksnap := _kapal_snapshot(90)
	var menara_snap = ksnap.get("menara", [])
	_semak(typeof(menara_snap) == TYPE_ARRAY and (menara_snap as Array).size() == 2,
		"10.2: snapshot kapal bawa sudut 2 menara rail gun")
	_simpan_b["kesan_senarai"] = []
	_ws_b.send_text(JSON.stringify({"type": "kapal_railgun", "id": 90, "aktif": true}))
	var rail_on := await _pump_sehingga(3000, func(): return _ada_kesan_b("bunyi",
		func(d): return str(d.get("nama", "")) == "railgun_on" and not bool(d.get("pos", true))))
	_semak(rail_on, "10.2: butang railgun hidup siar bunyi railgun_on")
	_ws_b.send_text(JSON.stringify({"type": "kapal_railgun", "id": 90, "aktif": false}))
	var rail_off := await _pump_sehingga(3000, func(): return _ada_kesan_b("bunyi",
		func(d): return str(d.get("nama", "")) == "railgun_off" and not bool(d.get("pos", true))))
	_semak(rail_off, "10.2: butang railgun mati siar bunyi railgun_off")

	# B keluar kapal: kesan teleport keluar disiarkan.
	_simpan_b["kesan_senarai"] = []
	_ws_b.send_text(JSON.stringify({"type": "kapal_keluar"}))
	var keluar := await _pump_sehingga(3000, func(): return _ada_kesan_b("kapal_keluar",
		func(d): return str(d.get("id", "")) == id_b))
	_semak(keluar, "10.2: kesan kapal_keluar (teleport) disiarkan untuk pemain lain")

	_selesai()


func _bilang_item(senarai: Array, id_item: String) -> int:
	var bil := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			bil += int(e.get("kuantiti", 0))
	return bil


func _selesai() -> void:
	if _ws_b != null:
		_ws_b.close()
	NetworkManager.aktif = false
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
