
extends Node2D

## Ujian headless aliran server Bee Hive MP: plan, bina, unlock, kos,
## snapshot klien kedua dan demolish (pulangkan bahan kepada pemilik).

const SERVER := preload("res://server/server_sesi.gd")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const BH := preload("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.gd")
const EMAIL_A := "bee.hive@shootingstar.test"
const EMAIL_B := "rakan.hive@shootingstar.test"
const FAILS := ["user://bee_hive_state.json", "user://bee_hive_plan_state.json", "user://pemain_inventori.json"]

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

func _ws_kesan(ws: WsPalsu, kesan: String) -> bool:
	return not _ws_cari(ws, "kesan", kesan).is_empty()

func _ws_cari(ws: WsPalsu, jenis: String, kesan: String = "") -> Dictionary:
	var hasil: Dictionary = {}
	for m in ws.mesej:
		if str(m.get("type", "")) != jenis:
			continue
		if kesan != "" and str(m.get("kesan", "")) != kesan:
			continue
		hasil = m
	return hasil

func _ws_ada(ws: WsPalsu, jenis: String) -> bool:
	for m in ws.mesej:
		if str(m.get("type", "")) == jenis:
			return true
	return false

func _set_unlock(srv, aktif: bool) -> void:
	var st: Dictionary = RS.state_baru()
	st["unlock"] = [RS.ID_BEE_HIVE] if aktif else []
	srv.set("_research_storage", {"grid:ujian": st})

func _set_inv(srv, email: String, jumlah: Dictionary) -> void:
	var inv: Dictionary = srv.get("_inventori_klien") as Dictionary
	inv.erase(email)
	for d in BH.kos_bina_data():
		var n := int(jumlah.get(str(d["id"]), 0))
		if n > 0:
			srv.call("_inventori_tambah", email, d, n)

func _kos_penuh() -> Dictionary:
	var m: Dictionary = {}
	for d in BH.kos_bina_data():
		m[str(d["id"])] = int(d["jumlah"])
	return m

func _bil(srv, email: String, id: String) -> int:
	return int(srv.call("_inventori_bilangan", email, id))

func _hive_count() -> int:
	var n := 0
	for h in get_tree().get_nodes_in_group("BeeHive"):
		if is_instance_valid(h) and h is Node2D and not h.is_queued_for_deletion():
			n += 1
	return n

func _cari_hive(pos: Vector2) -> Node2D:
	for h in get_tree().get_nodes_in_group("BeeHive"):
		if is_instance_valid(h) and h is Node2D and not h.is_queued_for_deletion() \
				and (h as Node2D).global_position.distance_to(pos) <= 8.0:
			return h as Node2D
	return null

func _keluar() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	_pulih_fail()
	print("UJIAN BEE HIVE MP BINA: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _jalan() -> void:
	await get_tree().process_frame
	_simpan_fail()

	# H1/H2: kos dan syarat kuasa guna data SP yang sama.
	var kos: Array = BH.kos_bina_data()
	var harap := _kos_penuh()
	var kos_ok := kos.size() == 4 and int(harap.get("item_0009", 0)) == 2 \
		and int(harap.get("item_0003", 0)) == 2 and int(harap.get("item_0019", 0)) == 1 \
		and int(harap.get("item_0020", 0)) == 1
	var tmp := BH.new()
	var kuasa_ok := float(tmp.power_required) > 0.0
	tmp.free()
	_semak(kos_ok and kuasa_ok, "H1: kos SP (2 Steel + 2 Raw Silica + 1 Head + 1 Body) dan syarat kuasa wujud")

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

	# H2: plan disimpan server dan disiar.
	srv.call("_bee_hive_plan", 1, {"x": 32.0, "y": 32.0, "rot": 0})
	_semak((srv.get("_plan_bee_hive") as Array).size() == 1 and _ws_kesan(ws2, "bee_hive_plan"),
		"H2: aliran bee_hive_plan disimpan dan disiar kepada klien lain")

	# H3: bina ditolak sebelum unlock.
	_set_unlock(srv, false)
	_set_inv(srv, EMAIL_A, _kos_penuh())
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_bina", 1, {"x": 32.0, "y": 32.0, "rot": 0})
	var err1 := _ws_cari(ws1, "ralat")
	_semak(str(err1.get("mesej", "")).contains("belum") and _hive_count() == 0
		and _bil(srv, EMAIL_A, "item_0009") == 2 and _bil(srv, EMAIL_A, "item_0003") == 2
		and _bil(srv, EMAIL_A, "item_0019") == 1 and _bil(srv, EMAIL_A, "item_0020") == 1,
		"H3: bina ditolak sebelum unlock, bahan tidak ditolak")
	_semak(not _ws_kesan(ws2, "bee_hive_bina"), "H3b: tiada siaran bee_hive_bina bila unlock tiada")

	# H4: bina ditolak bila bahan tak cukup (tiada potong separuh jalan).
	_set_unlock(srv, true)
	_set_inv(srv, EMAIL_A, {"item_0009": 1, "item_0003": 2, "item_0019": 1, "item_0020": 1})
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_bina", 1, {"x": 32.0, "y": 32.0, "rot": 0})
	var err2 := _ws_cari(ws1, "ralat")
	_semak(str(err2.get("mesej", "")).contains("bahan tak cukup") and _hive_count() == 0
		and _bil(srv, EMAIL_A, "item_0009") == 1 and _bil(srv, EMAIL_A, "item_0003") == 2
		and _bil(srv, EMAIL_A, "item_0019") == 1 and _bil(srv, EMAIL_A, "item_0020") == 1,
		"H4: bina ditolak bila bahan tak cukup, tiada potong separuh jalan")
	_semak(not _ws_kesan(ws2, "bee_hive_bina"), "H4b: tiada siaran bee_hive_bina bila bahan tak cukup")

	# H5-H8: bina berjaya selepas unlock dan bahan cukup.
	_set_inv(srv, EMAIL_A, {"item_0009": 3, "item_0003": 2, "item_0019": 1, "item_0020": 1})
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_bina", 1, {"x": 32.0, "y": 32.0, "rot": 0})
	var hive := _cari_hive(Vector2(32.0, 32.0))
	_semak(hive != null and bool(hive.get_meta("server_spawned", false))
		and str(hive.get_meta("pemilik", "")) == EMAIL_A,
		"H5: server spawn Bee Hive di tempat plan dengan pemilik betul")
	_semak(_bil(srv, EMAIL_A, "item_0009") == 1 and _bil(srv, EMAIL_A, "item_0003") == 0
		and _bil(srv, EMAIL_A, "item_0019") == 0 and _bil(srv, EMAIL_A, "item_0020") == 0,
		"H6: bahan ditolak sekali (3-2 Steel, 2-2 Raw Silica, 1-1 Head, 1-1 Body)")
	_semak((srv.get("_plan_bee_hive") as Array).is_empty()
		and (srv.get("_bee_hive") as Array).size() == 1,
		"H7: plan ditukar menjadi rekod Bee Hive")
	_semak(_ws_kesan(ws1, "bee_hive_bina") and _ws_kesan(ws2, "bee_hive_bina")
		and _ws_kesan(ws2, "bee_hive_plan_hapus") and _ws_ada(ws1, "inventori"),
		"H8: kedua-dua klien terima kesan bee_hive_bina (klien kedua nampak perabot)")

	# H9: bina tanpa plan ditolak.
	_set_inv(srv, EMAIL_A, _kos_penuh())
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_bina", 1, {"x": 64.0, "y": 64.0, "rot": 0})
	var err3 := _ws_cari(ws1, "ralat")
	_semak(str(err3.get("mesej", "")).contains("plan tiada") and _hive_count() == 1
		and _bil(srv, EMAIL_A, "item_0009") == 2 and _bil(srv, EMAIL_A, "item_0003") == 2,
		"H9: bina tanpa plan ditolak, bahan tidak ditolak")

	# H10: snapshot binaan untuk klien kedua ada bee_hive dan plan_bee_hive.
	ws2.mesej.clear()
	srv.call("_hantar_snapshot_binaan", 2)
	var snap: Dictionary = {}
	for m in ws2.mesej:
		if str(m.get("type", "")) == "snapshot_binaan":
			snap = m
	var ada_snap := false
	var bh_arr = snap.get("bee_hive", [])
	if typeof(bh_arr) == TYPE_ARRAY:
		for e in bh_arr:
			if typeof(e) == TYPE_DICTIONARY and Vector2(float(e.get("x", 0.0)), float(e.get("y", 0.0))).distance_to(Vector2(32.0, 32.0)) <= 8.0:
				ada_snap = true
	_semak(ada_snap and snap.has("bee_hive") and snap.has("plan_bee_hive"),
		"H10: snapshot binaan server mengandungi bee_hive untuk klien kedua")

	# H11-H13: demolish oleh klien lain pulangkan bahan kepada pemilik bina.
	_set_inv(srv, EMAIL_A, {})
	ws1.mesej.clear()
	ws2.mesej.clear()
	srv.call("_bee_hive_demolish", 2, {"x": 32.0, "y": 32.0})
	_semak(_hive_count() == 0 and (srv.get("_bee_hive") as Array).is_empty(),
		"H11: demolish MP buang Bee Hive dari server")
	_semak(_bil(srv, EMAIL_A, "item_0009") == 2 and _bil(srv, EMAIL_A, "item_0003") == 2
		and _bil(srv, EMAIL_A, "item_0019") == 1 and _bil(srv, EMAIL_A, "item_0020") == 1,
		"H12: demolish pulangkan bahan kepada pemilik yang bina")
	_semak(_bil(srv, EMAIL_B, "item_0009") == 0 and _bil(srv, EMAIL_B, "item_0003") == 0
		and _bil(srv, EMAIL_B, "item_0019") == 0 and _bil(srv, EMAIL_B, "item_0020") == 0,
		"H12b: pemain yang merobohkan tidak menerima bahan")
	var inv_ws1 := false
	for m in ws1.mesej:
		if str(m.get("type", "")) != "inventori":
			continue
		for e in (m.get("items", []) as Array):
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0009" and int(e.get("kuantiti", 0)) == 2:
				inv_ws1 = true
	_semak(inv_ws1 and _ws_kesan(ws1, "bee_hive_hapus") and _ws_kesan(ws2, "bee_hive_hapus"),
		"H13: pemilik dan klien lain terima kemas kini roboh")

	# H14-H15: simpan/muat server kekalkan Bee Hive, pemilik dan plan.
	srv.call("_bee_hive_plan", 1, {"x": 96.0, "y": 96.0, "rot": 90})
	_set_inv(srv, EMAIL_A, _kos_penuh())
	srv.call("_bee_hive_bina", 1, {"x": 96.0, "y": 96.0, "rot": 90})
	srv.call("_bee_hive_plan", 1, {"x": 128.0, "y": 96.0, "rot": 0})
	srv.call("_simpan_bee_hive")
	srv.call("_simpan_bee_hive_plan")
	var dunia2 := Node2D.new()
	add_child(dunia2)
	var srv2 = SERVER.new()
	srv2.set("_dunia", dunia2)
	srv2.call("_muat_bee_hive")
	srv2.call("_muat_bee_hive_plan")
	var ada_muat := false
	for n in get_tree().get_nodes_in_group("BeeHive"):
		if is_instance_valid(n) and n is Node2D and n.get_parent() == dunia2 \
				and (n as Node2D).global_position.distance_to(Vector2(96.0, 96.0)) <= 8.0:
			ada_muat = bool(n.get_meta("server_spawned", false)) and str(n.get_meta("pemilik", "")) == EMAIL_A
	_semak(ada_muat and (srv2.get("_bee_hive") as Array).size() == 1,
		"H14: simpan/muat server kekalkan Bee Hive dan pemilik")
	var plan_muat: Array = srv2.get("_plan_bee_hive") as Array
	_semak(plan_muat.size() == 1 and Vector2(float(plan_muat[0]["x"]), float(plan_muat[0]["y"])).distance_to(Vector2(128.0, 96.0)) <= 8.0,
		"H15: simpan/muat server kekalkan plan Bee Hive")

	await get_tree().process_frame
	_keluar()
