extends Node2D

## Ujian integrasi Part 11 (simpan/muat server lengkap).
## Dijalankan dua fasa terhadap server ujian port 8899 dengan salinan JSON /tmp:
##   --mod=fasa1 : sahkan state awal dimuat, ubah state (biome, kilang, kapal,
##                 threat/raider), tunggu simpanan berkala, sahkan fail JSON.
##   --mod=fasa2 : selepas server dimulakan semula, sahkan semua state pulih:
##                 kapal + upgrade (kedua-dua jenis kapal), turret, research,
##                 kilang, biome (madu/ratu/slot mati) dan threat + raider.

var URL := "ws://127.0.0.1:8899"
var DATA_DIR := ""
var MODE := "fasa1"
var lulus: bool = true

var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _snap_n: int = 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--data-dir="):
			DATA_DIR = arg.trim_prefix("--data-dir=")
		elif arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _proses_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		_simpan[jenis] = d
		if jenis == "snapshot_binaan":
			_snap_n += 1


func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		await get_tree().process_frame


func _tunggu(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Part11"}))
	if not await _tunggu(5000, func(): return _simpan.has("init")):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))


func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))


func _minta_snapshot() -> Dictionary:
	var n := _snap_n
	_hantar({"type": "minta_snapshot_binaan"})
	await _tunggu(3000, func(): return _snap_n > n)
	return _snap_binaan()


func _snap_binaan() -> Dictionary:
	var d = _simpan.get("snapshot_binaan", {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _senarai_kapal() -> Array:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("kapal", [])
	return s if typeof(s) == TYPE_ARRAY else []


func _kapal(id: int) -> Dictionary:
	for k in _senarai_kapal():
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}


func _musuh() -> Dictionary:
	var d = _simpan.get("musuh", {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _senarai_musuh() -> Array:
	var m = _musuh()
	var s = m.get("musuh", [])
	return s if typeof(s) == TYPE_ARRAY else []


func _senarai_sarang() -> Array:
	var m = _musuh()
	var s = m.get("sarang", [])
	return s if typeof(s) == TYPE_ARRAY else []


func _serangan() -> Dictionary:
	var m = _musuh()
	var s = m.get("serangan", {})
	return s if typeof(s) == TYPE_DICTIONARY else {}


func _lebah() -> Array:
	var hasil: Array = []
	for item in _senarai_musuh():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("jenis", "")).begins_with("lebah:"):
			hasil.append(item)
	return hasil


func _kira_ratu() -> int:
	var bil := 0
	for item in _lebah():
		if str(item.get("jenis", "")).contains("LebahRatu"):
			bil += 1
	return bil


func _raider() -> Array:
	var hasil: Array = []
	for item in _senarai_musuh():
		if typeof(item) == TYPE_DICTIONARY and str(item.get("jenis", "")) == "raider":
			hasil.append(item)
	return hasil


func _sarang_amber() -> Dictionary:
	var terbaik: Dictionary = {}
	var jarak := INF
	for s in _senarai_sarang():
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var p := Vector2(float(s.get("x", 0.0)), float(s.get("y", 0.0)))
		var j := p.distance_to(Vector2(0.0, -320.0))
		if j < jarak:
			jarak = j
			terbaik = s
	return terbaik


func _sarang_id(id: int) -> Dictionary:
	for s in _senarai_sarang():
		if typeof(s) == TYPE_DICTIONARY and int(s.get("id", 0)) == id:
			return s
	return {}


func _ada_xy(senarai: Array, x: float, y: float, tol: float = 1.5) -> bool:
	for e in senarai:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if absf(float(e.get("x", 0.0)) - x) <= tol and absf(float(e.get("y", 0.0)) - y) <= tol:
			return true
	return false


func _baca_json(nama: String) -> Variant:
	if DATA_DIR == "":
		return null
	var path := DATA_DIR.path_join(nama)
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var isi = JSON.parse_string(f.get_as_text())
	f.close()
	return isi


func _semak_kapal_awal(label: String) -> void:
	var k1 := _kapal(1)
	_semak(str(k1.get("jenis", "")) == "kapal_kecil" and int(k1.get("id", 0)) == 1,
		"%s: kapal_kecil id 1 wujud" % label)
	_semak(is_equal_approx(float(k1.get("hp", 0.0)), 40.0)
		and is_equal_approx(float(k1.get("x", 0.0)), -100.0)
		and is_equal_approx(float(k1.get("y", 0.0)), 200.0),
		"%s: kapal_kecil id 1 simpan HP/posisi" % label)
	var k2 := _kapal(2)
	_semak(str(k2.get("jenis", "")) == "kapal_lombong",
		"%s: kapal_lombong id 2 wujud" % label)
	_semak(is_equal_approx(float(k2.get("hp", 0.0)), 120.0)
		and is_equal_approx(float(k2.get("hp_maks", 0.0)), 125.0),
		"%s: kapal_lombong id 2 simpan HP/maks" % label)
	var up = k2.get("upgrade", {})
	var up_ok := typeof(up) == TYPE_DICTIONARY
	if up_ok:
		var u: Dictionary = up
		up_ok = int(u.get("gerudi", -1)) == 1 \
			and int(u.get("efisien_tenaga", -1)) == 2 \
			and int(u.get("reinforced_hull", -1)) == 3 \
			and int(u.get("harvest_module", -1)) == 2 \
			and int(u.get("power_drill", -1)) == 1
	_semak(up_ok, "%s: upgrade kapal_lombong dipulihkan lengkap" % label)


func _semak_binaan_awal(snap: Dictionary, label: String) -> void:
	var turret = snap.get("turret", [])
	var turret_ok := false
	if typeof(turret) == TYPE_ARRAY:
		for t in turret:
			if typeof(t) == TYPE_DICTIONARY \
					and absf(float(t.get("x", 0.0)) + 200.0) <= 1.5 \
					and absf(float(t.get("y", 0.0)) - 220.0) <= 1.5 \
					and int(t.get("hp", 0)) == 5:
				turret_ok = true
	_semak(turret_ok, "%s: turret hp 5 pada posisi tersimpan" % label)
	var meja = snap.get("research", [])
	var meja_ok := false
	if typeof(meja) == TYPE_ARRAY:
		for m in meja:
			if typeof(m) == TYPE_DICTIONARY \
					and absf(float(m.get("x", 0.0)) + 200.0) <= 1.5 \
					and absf(float(m.get("y", 0.0)) - 240.0) <= 1.5 \
					and int(m.get("hp", 0)) == 2:
				meja_ok = true
	_semak(meja_ok, "%s: meja research hp 2 pada posisi tersimpan" % label)
	var p = snap.get("penyelidikan", {})
	var p_ok := typeof(p) == TYPE_DICTIONARY \
		and str((p as Dictionary).get("aktif", "")) == "drone_berat" \
		and float((p as Dictionary).get("masa", 0.0)) > 1.0
	_semak(p_ok, "%s: research aktif drone_berat dengan masa > 1.0" % label)
	var factory = snap.get("factory", [])
	var kilang_ok := false
	if typeof(factory) == TYPE_ARRAY:
		for f in factory:
			if typeof(f) == TYPE_DICTIONARY \
					and absf(float(f.get("x", 0.0)) + 124.347) <= 1.5 \
					and absf(float(f.get("y", 0.0)) - 577.125) <= 1.5:
				kilang_ok = true
	_semak(kilang_ok, "%s: kilang angkasa pada posisi tersimpan" % label)


func _semak_habitat_awal(label: String) -> void:
	var ser := _serangan()
	_semak(int(ser.get("bunuh", -1)) == 35, "%s: threat bunuh 35%% dipulihkan" % label)
	var masa := float(ser.get("masa", -1.0))
	_semak(masa > 0.0 and masa <= 120.0, "%s: pemasa threat berjalan (%.1f s)" % [label, masa])
	var raiders := _raider()
	var ada_hp7 := false
	for r in raiders:
		if typeof(r) == TYPE_DICTIONARY and int(r.get("hp", 0)) == 7:
			ada_hp7 = true
	_semak(not raiders.is_empty(), "%s: raider gelombang dipulihkan (%d)" % [label, raiders.size()])
	_semak(ada_hp7, "%s: HP raider 7 dipulihkan" % label)


func _semak_biome_awal(label: String) -> bool:
	var sarang := _senarai_sarang()
	_semak(sarang.size() == 3, "%s: 3 sarang dimuatkan (%d)" % [label, sarang.size()])
	var lebah := _lebah()
	_semak(lebah.size() == 26 and _kira_ratu() == 0,
		"%s: 26 lebah biome tanpa ratu (%d, ratu %d)" % [label, lebah.size(), _kira_ratu()])
	var amber := _sarang_amber()
	_semak(not amber.is_empty() and int(amber.get("madu", -1)) == 3
		and not bool(amber.get("ratu_keluar", true)),
		"%s: sarang Amber madu 3, ratu belum keluar" % label)
	return sarang.size() == 3 and not amber.is_empty() and lebah.size() == 26


func _jalan() -> void:
	var id := await _sambung("part11.a@shootingstar.test")
	_semak(id != "", "klien mentah bersambung dan terima init (id %s)" % id)
	if id == "":
		_selesai()
		return
	var dapat := await _tunggu(5000, func():
		return _simpan.has("kapal") and _simpan.has("snapshot_binaan") \
			and _senarai_sarang().size() == 3 and not _senarai_musuh().is_empty())
	if not dapat:
		_semak(false, "terima kapal, snapshot_binaan dan snapshot musuh")
		_selesai()
		return
	if MODE == "fasa1":
		await _fasa1()
	else:
		await _fasa2()
	_selesai()


func _fasa1() -> void:
	# 1) State tersimpan dimuat pada mula server.
	_semak_kapal_awal("fasa1")
	_semak_binaan_awal(_snap_binaan(), "fasa1")
	_semak_habitat_awal("fasa1")
	if not _semak_biome_awal("fasa1"):
		return
	var amber_awal := _sarang_amber()
	var id_amber := int(amber_awal.get("id", 0))
	var pos_amber := Vector2(float(amber_awal.get("x", 0.0)), float(amber_awal.get("y", 0.0)))

	# 2) Kilang sedang membina kapal: tunggu siap -> kapal baharu disimpan.
	var siap_bina := await _tunggu(6000, func(): return not _kapal(5).is_empty())
	_semak(siap_bina, "kilang siapkan kapal baharu id 5")
	var snap2 := await _minta_snapshot()
	if not snap2.is_empty():
		_semak_binaan_awal(snap2, "fasa1-selepas-bina")
		var kilang_siap := false
		for f in (snap2.get("factory", []) as Array):
			if typeof(f) == TYPE_DICTIONARY \
					and absf(float(f.get("x", 0.0)) + 124.347) <= 1.5 \
					and absf(float(f.get("y", 0.0)) - 577.125) <= 1.5:
				var h = f.get("hologram", {})
				if typeof(h) == TYPE_DICTIONARY and not bool(h.get("aktif", true)) \
						and str(h.get("jenis", "x")) == "":
					kilang_siap = true
		_semak(kilang_siap, "hologram kilang kosong selepas kapal siap")
	var k5 := _kapal(5)
	_semak(str(k5.get("jenis", "")) == "kapal_kecil", "kapal kilang id 5 jenis kapal_kecil")

	# 3) Biome: harvest Amber -> madu turun, ratu keluar; bunuh seorang pekerja.
	_hantar({"type": "pos", "x": pos_amber.x, "y": pos_amber.y, "state": "base", "rot_visual": 0.0,
		"tool_weapon": {"left_hand": "item_0044", "right_hand": "item_0045"}})
	await _pump(250)
	_hantar({"type": "sarang_harvest", "id": id_amber})
	var harvest_ok := await _tunggu(4000, func():
		var s := _sarang_id(id_amber)
		return int(s.get("madu", -1)) == 2 and bool(s.get("ratu_keluar", false)))
	var sarang_lepas := _sarang_id(id_amber)
	_semak(harvest_ok, "harvest Amber: madu 2 dan ratu_keluar true (madu %d)" % int(sarang_lepas.get("madu", -1)))
	_semak(bool(sarang_lepas.get("habis", true)) == false, "sarang Amber belum habis")
	var ratu_ok := await _tunggu(3000, func(): return _kira_ratu() >= 1)
	_semak(ratu_ok and _lebah().size() == 27,
		"ratu Amber muncul dalam snapshot (lebah %d, ratu %d)" % [_lebah().size(), _kira_ratu()])
	var id_pekerja := 0
	for l in _lebah():
		if str(l.get("jenis", "")).contains("LebahPekerja"):
			id_pekerja = int(l.get("id", 0))
			break
	_semak(id_pekerja > 0, "jumpa lebah pekerja untuk ujian slot mati")
	if id_pekerja > 0:
		_hantar({"type": "musuh", "id": id_pekerja, "damage": 20.0})
		var mati_ok := await _tunggu(3000, func():
			for l in _lebah():
				if int(l.get("id", 0)) == id_pekerja:
					return false
			return true)
		_semak(mati_ok and _lebah().size() == 26,
			"pekerja mati hilang dari snapshot (lebah %d)" % _lebah().size())

	# 4) Tunggu simpanan berkala + semak fail JSON.
	await _pump(1500)
	var biome_json = _baca_json("biome_server.json")
	var biome_slot_mati := false
	if typeof(biome_json) == TYPE_DICTIONARY:
		for k in ((biome_json as Dictionary).get("koloni", []) as Array):
			if typeof(k) != TYPE_DICTIONARY:
				continue
			for sl in (k.get("slot", []) as Array):
				if typeof(sl) == TYPE_DICTIONARY and not bool(sl.get("hidup", true)):
					biome_slot_mati = true
	_semak(biome_slot_mati, "biome_server.json simpan slot pekerja mati")
	var habitat_json = _baca_json("habitat_server.json")
	var habitat_ok := typeof(habitat_json) == TYPE_DICTIONARY
	if habitat_ok:
		var hd: Dictionary = habitat_json
		var th: Dictionary = hd.get("threat", {})
		var ra: Dictionary = hd.get("raider", {})
		var th_masa := float(th.get("masa", -1.0))
		habitat_ok = int(th.get("bunuh", -1)) == 35 and th_masa > 0.0 and th_masa <= 120.0 \
			and (ra.get("penyerang", []) as Array).size() >= 1
	_semak(habitat_ok, "habitat_server.json simpan threat + raider")
	var kapal_json = _baca_json("kapal_server.json")
	var kapal_fail_ok := typeof(kapal_json) == TYPE_DICTIONARY
	if kapal_fail_ok:
		var kd: Dictionary = kapal_json
		var senarai: Dictionary = kd.get("kapal", {})
		kapal_fail_ok = senarai.has("1") and senarai.has("2") and senarai.has("5")
	_semak(kapal_fail_ok, "kapal_server.json simpan kapal id 1, 2 dan 5")
	var factory_json = _baca_json("factory_state.json")
	var factory_ok := typeof(factory_json) == TYPE_DICTIONARY
	if factory_ok:
		var fd: Dictionary = factory_json
		var fs: Array = fd.get("factory", [])
		factory_ok = fs.size() >= 1
		if factory_ok:
			var h: Dictionary = (fs[0] as Dictionary).get("hologram", {})
			factory_ok = not bool(h.get("aktif", true)) and str(h.get("jenis", "x")) == ""
	_semak(factory_ok, "factory_state.json simpan hologram kosong selepas siap")
	var research_json = _baca_json("research_state.json")
	var research_ok := typeof(research_json) == TYPE_DICTIONARY
	if research_ok:
		var pd: Dictionary = research_json
		var pen: Dictionary = pd.get("penyelidikan", {})
		research_ok = str(pen.get("aktif", "")) == "drone_berat" and float(pen.get("masa", 0.0)) > 1.0
	_semak(research_ok, "research_state.json simpan projek aktif")
	var turret_json = _baca_json("turret_state.json")
	var turret_ok := typeof(turret_json) == TYPE_ARRAY
	if turret_ok:
		var jumpa := false
		for t in (turret_json as Array):
			if typeof(t) == TYPE_DICTIONARY \
					and absf(float(t.get("x", 0.0)) + 200.0) <= 1.5 \
					and absf(float(t.get("y", 0.0)) - 220.0) <= 1.5 \
					and int(t.get("hp", 0)) == 5:
				jumpa = true
		turret_ok = jumpa
	_semak(turret_ok, "turret_state.json simpan turret hp 5")


func _fasa2() -> void:
	# Semua state mesti pulih selepas server dimulakan semula.
	_semak_kapal_awal("fasa2")
	_semak_binaan_awal(_snap_binaan(), "fasa2")
	_semak_habitat_awal("fasa2")
	_semak(str(_kapal(5).get("jenis", "")) == "kapal_kecil",
		"fasa2: kapal id 5 yang dibina kilang masih wujud")
	var sarang := _senarai_sarang()
	var amber := _sarang_amber()
	_semak(sarang.size() == 3, "fasa2: 3 sarang dipulihkan (%d)" % sarang.size())
	_semak(bool(amber.get("ratu_keluar", false)),
		"fasa2: sarang Amber kekal ratu_keluar true")
	var madu := int(amber.get("madu", -1))
	_semak(madu >= 0 and madu <= 14,
		"fasa2: medan madu Amber sah (%d)" % madu)
	var pen = _snap_binaan().get("penyelidikan", {})
	var masa_research: float = 0.0
	if typeof(pen) == TYPE_DICTIONARY:
		masa_research = float((pen as Dictionary).get("masa", 0.0))
	_semak(str((pen as Dictionary).get("aktif", "")) == "drone_berat" and masa_research > 2.0,
		"fasa2: kemajuan research drone_berat diteruskan (%.2f s)" % masa_research)
	_semak(_lebah().size() == 26 and _kira_ratu() == 1,
		"fasa2: 26 lebah dengan 1 ratu (slot mati dipulihkan) (%d, ratu %d)" % [
			_lebah().size(), _kira_ratu()])
	var kilang_siap := false
	for f in (_snap_binaan().get("factory", []) as Array):
		if typeof(f) == TYPE_DICTIONARY \
				and absf(float(f.get("x", 0.0)) + 124.347) <= 1.5:
			var h = f.get("hologram", {})
			if typeof(h) == TYPE_DICTIONARY and not bool(h.get("aktif", true)):
				kilang_siap = true
	_semak(kilang_siap, "fasa2: hologram kilang kekal kosong")


func _selesai() -> void:
	if _ws != null:
		_ws.close()
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
