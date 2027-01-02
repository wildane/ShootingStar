
extends Node2D

## Ujian headless tugasan pekerja Bee Hive: senarai tugasan, butang panel,
## simpan/muat SP dan aliran server MP (bee_hive_tugas).

const HIVE := preload("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn")
const BH := preload("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.gd")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const SERVER := preload("res://server/server_sesi.gd")
const MW := preload("res://scene/level_3/MultiplayerWorld.gd")
const EMAIL_A := "bee.hive@shootingstar.test"
const EMAIL_B := "rakan.hive@shootingstar.test"
const FAILS := ["user://bee_hive_state.json", "user://bee_hive_plan_state.json", "user://pemain_inventori.json"]
const LIST_PATH := "CanvasLayer/MenuUI/VBoxContainer/ScrollContainer/SenaraiKoloni"
const PANEL_PATH := "CanvasLayer/MenuUI"

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true
var _sandaran: Dictionary = {}

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _simpan_fail() -> void:
	for p in FAILS:
		_sandaran[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else null

func _pulih_fail() -> void:
	for p in FAILS:
		var d = _sandaran.get(p, null)
		if d == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_buffer(d)
				f.close()

func _cari(nod: Node, nama: String) -> Node:
	if nod == null:
		return null
	if str(nod.name) == nama:
		return nod
	for a in nod.get_children():
		var h := _cari(a, nama)
		if h != null:
			return h
	return null

func _label(nod: Node, nama: String) -> Label:
	return _cari(nod, nama) as Label if nod != null else null

func _baris(list_box: Node, koloni: String, indeks: int) -> Node:
	var kad := list_box.get_node_or_null("Koloni" + koloni) if list_box != null else null
	var sen := _cari(kad, "SenaraiPekerja") if kad != null else null
	if sen == null or indeks < 0 or indeks >= sen.get_child_count():
		return null
	return sen.get_child(indeks)

func _ws_cari(ws: WsPalsu, jenis: String, kesan: String = "") -> Dictionary:
	var hasil: Dictionary = {}
	for m in ws.mesej:
		if str(m.get("type", "")) != jenis:
			continue
		if kesan != "" and str(m.get("kesan", "")) != kesan:
			continue
		hasil = m
	return hasil

func _set_unlock_serv(srv, ids: Array) -> void:
	var st: Dictionary = RS.state_baru()
	st["unlock"] = ids.duplicate()
	srv.set("_research_storage", {"grid:ujian": st})

func _cari_hive(pos: Vector2, parent_filter: Node = null) -> Node2D:
	for h in get_tree().get_nodes_in_group("BeeHive"):
		if not is_instance_valid(h) or not (h is Node2D) or h.is_queued_for_deletion():
			continue
		if parent_filter != null and h.get_parent() != parent_filter:
			continue
		if (h as Node2D).global_position.distance_to(pos) <= 8.0:
			return h as Node2D
	return null

func _keluar() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	RS.reset_unlock_sesi()
	_pulih_fail()
	print("UJIAN BEE HIVE TUGAS: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _jalan() -> void:
	await get_tree().process_frame
	_simpan_fail()
	RS.reset_unlock_sesi()

	# B1: senarai tugasan dan lalai.
	var senarai: Array = BH.senarai_tugasan()
	var urut_ok := senarai.size() == 4 and str(senarai[0]) == "Idle" \
		and str(senarai[1]) == "Gather Pollen" and str(senarai[2]) == "Gather Beeswax" \
		and str(senarai[3]) == "Guard"
	_semak(urut_ok and BH.tugas_lalai() == "Idle" and BH.tugas_sah("Guard") and not BH.tugas_sah("Fly"),
		"B1: empat tugasan Idle, Gather Pollen, Gather Beeswax, Guard; lalai Idle")

	# B2-B3: panel sama saiz, setiap pekerja ada satu butang tugasan dan lalai Idle.
	var hive: Node = HIVE.instantiate()
	add_child(hive)
	await get_tree().process_frame
	RS.tambah_unlock_sesi(["bee_worker_amber", "bee_worker_nila", "bee_worker_magma"])
	hive.call("_buka_panel")
	await get_tree().process_frame
	var panel := hive.get_node_or_null(PANEL_PATH) as Control
	var list_box := hive.get_node_or_null(LIST_PATH)
	_semak(panel != null and panel.custom_minimum_size == Vector2(264, 472) and list_box != null,
		"B2: saiz panel kekal 264x472")
	var jumlah_butang := 0
	var semua_idle := true
	var semua_satu_butang := true
	for kol in ["Amber", "Nila", "Magma"]:
		var kid := str(kol).to_lower()
		for i in BH.kapasiti_koloni(kid):
			var row := _baris(list_box, kol, i)
			if row == null:
				semua_satu_butang = false
				continue
			var lbl := _label(row, "StatusPekerja")
			if lbl == null or lbl.text != "Idle":
				semua_idle = false
			var btn := _cari(row, "ButangTugas") as Button
			if btn == null:
				semua_satu_butang = false
			else:
				jumlah_butang += 1
			if str(hive.call("tugasan_pekerja", kid, i)) != "Idle":
				semua_idle = false
	_semak(jumlah_butang == 19 and semua_satu_butang and semua_idle,
		"B3: setiap 19 pekerja ada satu ButangTugas dan lalai Idle")

	# B4: klik butang pusing senarai tugasan.
	var row_a0 := _baris(list_box, "Amber", 0)
	var btn_a0 := _cari(row_a0, "ButangTugas") as Button
	var jangka := ["Gather Pollen", "Gather Beeswax", "Guard", "Idle"]
	var pusing_ok := btn_a0 != null
	if btn_a0 != null:
		for j in jangka:
			btn_a0.emit_signal("pressed")
			var lbl_now := _label(row_a0, "StatusPekerja")
			if str(hive.call("tugasan_pekerja", "amber", 0)) != j or lbl_now == null or lbl_now.text != j:
				pusing_ok = false
	_semak(pusing_ok and panel.custom_minimum_size == Vector2(264, 472),
		"B4: klik butang pusing Idle -> Gather Pollen -> Gather Beeswax -> Guard -> Idle")

	# B5: logik set tugasan tolak input tidak sah.
	hive.call("set_tugasan_pekerja", "amber", 0, "Gather Pollen")
	hive.call("set_tugasan_pekerja", "nila", 3, "Guard")
	hive.call("set_tugasan_pekerja", "magma", 4, "Gather Beeswax")
	var tolak_ok := bool(hive.call("set_tugasan_pekerja", "amber", 6, "Guard")) == false \
		and bool(hive.call("set_tugasan_pekerja", "amber", -1, "Guard")) == false \
		and bool(hive.call("set_tugasan_pekerja", "tiada", 0, "Guard")) == false \
		and bool(hive.call("set_tugasan_pekerja", "amber", 0, "Fly")) == false \
		and str(hive.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen" \
		and _label(_baris(list_box, "Nila", 3), "StatusPekerja") != null \
		and _label(_baris(list_box, "Nila", 3), "StatusPekerja").text == "Guard"
	_semak(tolak_ok, "B5: set_tugasan_pekerja tolak koloni/indeks/tugasan tidak sah dan kemas kini label")

	# B6-B7: simpan/muat SP melalui SaveComponent dan data tambahan.
	var sc := hive.get_node_or_null("SaveComponent")
	var data_save: Dictionary = sc.call("get_data") if sc != null else {}
	var tugs_save = data_save.get("bee_hive_tugasan", {})
	_semak(sc != null and typeof(tugs_save) == TYPE_DICTIONARY \
		and str(tugs_save.get("amber:0", "")) == "Gather Pollen" \
		and str(tugs_save.get("nila:3", "")) == "Guard" \
		and str(tugs_save.get("magma:4", "")) == "Gather Beeswax",
		"B6: SaveComponent simpan tugasan pekerja")
	hive.queue_free()
	await get_tree().process_frame
	var hive2: Node = HIVE.instantiate()
	add_child(hive2)
	await get_tree().process_frame
	hive2.call("pakai_data_simpanan_tambahan", JSON.parse_string(JSON.stringify(data_save)))
	hive2.call("_buka_panel")
	await get_tree().process_frame
	var list2 := hive2.get_node_or_null(LIST_PATH)
	var lbl_simpan := _label(_baris(list2, "Nila", 3), "StatusPekerja")
	_semak(str(hive2.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen" \
		and str(hive2.call("tugasan_pekerja", "nila", 3)) == "Guard" \
		and str(hive2.call("tugasan_pekerja", "magma", 4)) == "Gather Beeswax" \
		and str(hive2.call("tugasan_pekerja", "amber", 1)) == "Idle" \
		and lbl_simpan != null and lbl_simpan.text == "Guard",
		"B7: tugasan kekal selepas simpan/muat JSON dan dipaparkan dalam panel")
	hive2.queue_free()
	await get_tree().process_frame

	# B8-B13: aliran server MP.
	var ws1 := WsPalsu.new()
	var ws2 := WsPalsu.new()
	var srv = SERVER.new()
	srv.set("_dunia", self)
	var klien := {
		1: {"email": EMAIL_A, "pos": Vector2.ZERO, "dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws1},
		2: {"email": EMAIL_B, "pos": Vector2.ZERO, "dalam_kapal": false, "siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws2},
	}
	srv.set("_klien", klien)
	srv.set("_inventori_klien", {})
	_set_unlock_serv(srv, ["bee_worker_amber", "bee_worker_nila"])
	var h_srv: Node = HIVE.instantiate()
	h_srv.set_meta("server_spawned", true)
	h_srv.set_meta("pemilik", EMAIL_A)
	add_child(h_srv)
	h_srv.global_position = Vector2(48.0, 48.0)
	await get_tree().process_frame

	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_tugas", 1, {"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": 0, "tugas": "Gather Pollen"})
	var m1 := _ws_cari(ws1, "kesan", "bee_hive_tugas")
	var m2 := _ws_cari(ws2, "kesan", "bee_hive_tugas")
	_semak(str(h_srv.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen" \
		and str(m1.get("tugas", "")) == "Gather Pollen" and str(m2.get("tugas", "")) == "Gather Pollen" \
		and str(m2.get("koloni", "")) == "amber" and int(m2.get("indeks", -1)) == 0 \
		and Vector2(float(m2.get("x", 0.0)), float(m2.get("y", 0.0))).distance_to(Vector2(48.0, 48.0)) <= 8.0,
		"B8: permintaan sah ubah tugasan di server dan disiar kepada kedua-dua klien")

	var rekod: Array = srv.get("_bee_hive") as Array
	var ada_rekod := false
	for e in rekod:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0))).distance_to(Vector2(48.0, 48.0)) > 8.0:
			continue
		var t = e.get("tugasan", {})
		if typeof(t) == TYPE_DICTIONARY and str(t.get("amber:0", "")) == "Gather Pollen":
			ada_rekod = true
	_semak(ada_rekod, "B9: rekod server _bee_hive simpan tugasan pekerja")

	ws2.mesej.clear()
	srv.call("_hantar_snapshot_binaan", 2)
	var snap: Dictionary = {}
	for m in ws2.mesej:
		if str(m.get("type", "")) == "snapshot_binaan":
			snap = m
	var snap_bh: Dictionary = {}
	for e in (snap.get("bee_hive", []) as Array):
		if typeof(e) == TYPE_DICTIONARY \
				and Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0))).distance_to(Vector2(48.0, 48.0)) <= 8.0:
			snap_bh = e
	var snap_tugs = snap_bh.get("tugasan", {})
	_semak(typeof(snap_tugs) == TYPE_DICTIONARY and str(snap_tugs.get("amber:0", "")) == "Gather Pollen",
		"B10: snapshot binaan server bawa tugasan Bee Hive")

	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_tugas", 2, {"x": 48.0, "y": 48.0, "koloni": "nila", "indeks": 2, "tugas": "Guard"})
	_semak(str(h_srv.call("tugasan_pekerja", "nila", 2)) == "Guard" \
		and str(_ws_cari(ws1, "kesan", "bee_hive_tugas").get("tugas", "")) == "Guard" \
		and str(_ws_cari(ws2, "kesan", "bee_hive_tugas").get("tugas", "")) == "Guard",
		"B11: klien kedua boleh hantar permintaan sah dan semua klien nampak tugasan sama")

	var kes_sah := str(h_srv.call("tugasan_pekerja", "amber", 0))
	var req_tak_sah := [
		{"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": 0, "tugas": "Fly"},
		{"x": 48.0, "y": 48.0, "koloni": "tiada", "indeks": 0, "tugas": "Guard"},
		{"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": 6, "tugas": "Guard"},
		{"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": -1, "tugas": "Guard"},
		{"x": 48.0, "y": 48.0, "koloni": "magma", "indeks": 0, "tugas": "Guard"},
		{"x": 140.0, "y": 140.0, "koloni": "amber", "indeks": 0, "tugas": "Guard"},
	]
	var semua_ditolak := true
	for req in req_tak_sah:
		ws1.mesej.clear()
		ws2.mesej.clear()
		srv.call("_bee_hive_tugas", 1, req)
		if _ws_cari(ws1, "ralat").is_empty() or not _ws_cari(ws2, "kesan", "bee_hive_tugas").is_empty():
			semua_ditolak = false
		if str(h_srv.call("tugasan_pekerja", "amber", 0)) != kes_sah:
			semua_ditolak = false
	var k1: Dictionary = (srv.get("_klien") as Dictionary)[1]
	k1["pos"] = Vector2(1000.0, 1000.0)
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_tugas", 1, {"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": 1, "tugas": "Guard"})
	if _ws_cari(ws1, "ralat").is_empty() or not _ws_cari(ws2, "kesan", "bee_hive_tugas").is_empty():
		semua_ditolak = false
	k1["pos"] = Vector2.ZERO
	_semak(semua_ditolak and str(h_srv.call("tugasan_pekerja", "amber", 1)) == "Idle",
		"B12: permintaan tidak sah (tugasan/koloni/indeks/terkunci/tanpa nod/terlalu jauh) ditolak tanpa siaran")

	srv.call("_simpan_bee_hive")
	var dunia2 := Node2D.new()
	add_child(dunia2)
	var srv2 = SERVER.new()
	srv2.set("_dunia", dunia2)
	srv2.call("_muat_bee_hive")
	var h_muat := _cari_hive(Vector2(48.0, 48.0), dunia2)
	_semak(h_muat != null and str(h_muat.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen" \
		and str(h_muat.call("tugasan_pekerja", "nila", 2)) == "Guard" \
		and bool(h_muat.get_meta("server_spawned", false)),
		"B13: tugasan kekal selepas simpan/muat server")
	dunia2.queue_free()
	await get_tree().process_frame

	# B14-B15: handler klien guna logik yang sama (tugasan dan snapshot).
	h_srv.queue_free()
	await get_tree().process_frame
	var h_klien: Node = HIVE.instantiate()
	h_klien.set_meta("server_spawned", true)
	add_child(h_klien)
	h_klien.global_position = Vector2(48.0, 48.0)
	await get_tree().process_frame
	var ibu := Node2D.new()
	ibu.name = "IbuUji"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(MW)
	ibu.add_child(mw)
	await get_tree().process_frame
	mw.call("_main_kesan_bee_hive_tugas", {"x": 48.0, "y": 48.0, "koloni": "amber", "indeks": 0, "tugas": "Gather Pollen"})
	_semak(str(h_klien.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen",
		"B14: handler klien bee_hive_tugas guna logik tugasan yang sama")
	mw.call("_main_kesan_bee_hive_bina", {"x": 80.0, "y": 48.0, "rot": 0, "tugasan": snap_tugs})
	await get_tree().process_frame
	var h_snap := _cari_hive(Vector2(80.0, 48.0))
	_semak(h_snap != null and str(h_snap.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen" \
		and bool(h_snap.get_meta("server_spawned", false)),
		"B15: snapshot binaan pulihkan tugasan Bee Hive di klien")

	# B16: klik dalam MP tidak ubah lokal; klik dalam SP ubah terus.
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	h_klien.call("_tekan_tugas", "amber", 0)
	var tak_lokal := str(h_klien.call("tugasan_pekerja", "amber", 0)) == "Gather Pollen"
	NetworkManager.aktif = false
	h_klien.call("_tekan_tugas", "amber", 0)
	_semak(tak_lokal and str(h_klien.call("tugasan_pekerja", "amber", 0)) == "Gather Beeswax",
		"B16: dalam MP klik hantar ke server tanpa ubah lokal; dalam SP klik terus ubah")

	await get_tree().process_frame
	_keluar()
