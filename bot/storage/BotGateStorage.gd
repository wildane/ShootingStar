extends RefCounted

## Pengendali pintu modul storage. Semua pengiraan titik luar/tengah/dalam
## dibuat oleh BotNavStorage menggunakan paksi bukaan sebenar GridNavigasi
## asteroid dan data BuildGrid/group Pintu. Tiada koordinat tetap atau kotak
## buta; pintu dipindah/dibina semula akan dicari semula setiap kali.

var bot: Node
## Pintu/gate terakhir yang berjaya digunakan (contoh titik masuk asteroid).
var _pintu_terakhir: Dictionary = {}

func _init(b: Node) -> void:
	bot = b

func cari_gate() -> void:
	bot._gate = null
	for g in bot.get_tree().get_nodes_in_group("Pintu"):
		if g is Node2D and is_instance_valid(g):
			bot._gate = g
			break
	if bot._gate == null and bot._level != null:
		bot._gate = bot._level.get_node_or_null("Y_Sort_Container/Doorway") as Node2D
	if bot._gate != null:
		bot._log("Gate dijumpai di (%.0f, %.0f)" % [bot._gate.global_position.x, bot._gate.global_position.y])

func _ruang_fizik() -> PhysicsDirectSpaceState2D:
	if bot.bot_nav_storage != null:
		var r = bot.bot_nav_storage.ruang_fizik()
		if r != null:
			return r
	if bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.is_inside_tree():
		var w: World2D = bot._pemain.get_world_2d()
		if w != null:
			return w.direct_space_state
	return null

func _dalam_base_raycast(c: Vector2) -> bool:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.dalam_base_fizikal(c)
	return false

func _calon_pintu() -> Array:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.calon_pintu_semua()
	return []

func _gen_bot() -> int:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return int(bot.get("_generasi_teleport"))
	return 0

func _dibatalkan(gen: int) -> bool:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return gen != int(bot.get("_generasi_teleport"))
	return false

func _lepas_input() -> void:
	for nama in ["bot_input_lombong", "bot_input_asteroid", "bot_input_storage", "bot_input_energi", "bot_input_pulih"]:
		var inp = bot.get(nama)
		if inp != null and is_instance_valid(inp) and inp.has_method("lepas_semua_wasd"):
			inp.call("lepas_semua_wasd")

func simpan_pintu(info: Dictionary) -> void:
	if info.is_empty():
		return
	_pintu_terakhir = info.duplicate(false)

func pintu_terakhir() -> Dictionary:
	return _pintu_terakhir.duplicate(false)

func reset_pintu() -> void:
	_pintu_terakhir = {}

func _info_pintu_sah(info: Dictionary) -> bool:
	if info.is_empty():
		return false
	var jenis := str(info.get("jenis", ""))
	if jenis == "asteroid":
		var pos = info.get("pos", Vector2.INF)
		return pos is Vector2 and (pos as Vector2) != Vector2.INF
	var pusat = info.get("pusat", Vector2.INF)
	if not (pusat is Vector2) or (pusat as Vector2) == Vector2.INF:
		return false
	var node = info.get("node", null)
	if node != null and not is_instance_valid(node):
		return false
	return true

func _simpan_gate_utama(gate: Node2D) -> void:
	if gate == null or not is_instance_valid(gate):
		return
	simpan_pintu({"jenis": "utama", "pusat": gate.global_position, "node": gate})

func _di_botbase_fiz() -> bool:
	if bot == null or not is_instance_valid(bot):
		return false
	if bot.bot_gate != null and is_instance_valid(bot.bot_gate) and bot.bot_gate.has_method("_bot_di_botbase"):
		return bool(bot.bot_gate.call("_bot_di_botbase"))
	return true

## Botbase utama ada gate Doorway + stesen cas/smelter neutral. Gate ini satu-
## satunya jalan antara dalam asteroid (BaseState) dan angkasa (AngkasaState),
## jadi ia mesti diguna walaupun bot jauh dari kotak base utama.
func _ada_gate_utama() -> bool:
	if bot == null or not is_instance_valid(bot):
		return false
	if bot.bot_gate == null or not is_instance_valid(bot.bot_gate):
		return false
	if not bot.bot_gate.has_method("adalah_botbase"):
		return false
	if not bool(bot.bot_gate.call("adalah_botbase")):
		return false
	if bot._gate == null or not is_instance_valid(bot._gate):
		if bot.bot_gate.has_method("cari_gate"):
			bot.bot_gate.call("cari_gate")
	return _di_botbase_fiz() and bot._gate != null and is_instance_valid(bot._gate) and bot._gate is Node2D

func _keadaan_gate_ok(ke_angkasa: bool, gate: Node2D) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain) or gate == null:
		return false
	var pos: Vector2 = bot._pemain.global_position
	if ke_angkasa:
		# Berjaya ikut posisi fizikal sahaja: sudah di sisi angkasa gate.
		return pos.y < gate.global_position.y - 4.0
	# Masuk: sudah di sisi base gate.
	return pos.y > gate.global_position.y + 4.0

func _gate_dalam_julat(gate: Node2D) -> bool:
	if gate == null or not is_instance_valid(gate) or bot._pemain == null:
		return false
	if bot._gate != gate:
		if bot._gate != null and is_instance_valid(bot._gate):
			return bool(bot._gate.get("player_in_range"))
		return bool(gate.get("player_in_range"))
	return bool(gate.get("player_in_range"))

func _dalam_bilik_gate(gate: Node2D) -> bool:
	if gate == null or not is_instance_valid(gate) or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var pusat: Vector2 = gate.global_position + Vector2(0.0, 37.0)
	var lvl = bot.get("_level")
	if lvl != null and is_instance_valid(lvl):
		var gw = lvl.get_node_or_null("Y_Sort_Container/GateWalls")
		if gw is Node2D:
			pusat = (gw as Node2D).global_position
	return bot._pemain.global_position.distance_to(pusat) <= 90.0

func _calon_titik_gate(_ke_angkasa: bool, gate: Node2D) -> Array:
	var gp: Vector2 = gate.global_position
	var hasil: Array = []
	if _dalam_bilik_gate(gate):
		# Dalam bilik base: titik di bawah gate (sisi dalam, y lebih besar).
		for off in [Vector2(0.0, 10.0), Vector2(-12.0, 4.0), Vector2(12.0, 4.0), Vector2(-8.0, 14.0), Vector2(8.0, 14.0)]:
			hasil.append(gp + (off as Vector2))
	else:
		# Di luar bilik base (asteroid/angkasa): berdiri di atas dinding base,
		# masih dalam kawasan Area2D gate. Klik dari sini akan teleport ke
		# (144,200) BaseState dalam base; klik kedua membawa ke angkasa.
		for off in [Vector2(0.0, -68.0), Vector2(-12.0, -68.0), Vector2(12.0, -68.0), Vector2(-6.0, -66.0), Vector2(6.0, -66.0)]:
			hasil.append(gp + (off as Vector2))
	return hasil

func _guna_gate_utama(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var label := "keluar base" if ke_angkasa else "masuk base"
	var gen := _gen_bot()
	if bot._gate == null or not is_instance_valid(bot._gate):
		if bot.bot_gate != null and bot.bot_gate.has_method("cari_gate"):
			bot.bot_gate.call("cari_gate")
	if bot._gate == null or not is_instance_valid(bot._gate) or not (bot._gate is Node2D):
		bot._log("Gate %s: gate utama tiada." % label)
		return false
	var gate: Node2D = bot._gate as Node2D
	# Semakan sudah melintas ikut posisi fizikal, bukan BaseState/AngkasaState.
	if _keadaan_gate_ok(ke_angkasa, gate):
		bot._log("Gate %s: bot sudah di sisi %s (posisi)." % [label, "angkasa" if ke_angkasa else "base"])
		_simpan_gate_utama(gate)
		return true
	if not ke_angkasa and _dalam_bilik_gate(gate):
		bot._log("Gate %s: bot sudah dalam base." % label)
		_simpan_gate_utama(gate)
		return true
	# Laluan kongsi BotNav: A* grid penuh ke zon interaksi pintu permanen,
	# klik sekali, tunggu posisi berubah, cuba sekali lagi jika perlu.
	var nav_k = bot.bot_nav_storage
	if nav_k != null and nav_k.has_method("lintas_pintu") and nav_k.has_method("cari_pintu") and nav_k.has_method("ada_grid") and bool(nav_k.ada_grid()):
		var info_k: Dictionary = nav_k.cari_pintu(Vector2.INF, not ke_angkasa)
		if bool(info_k.get("ok", false)):
			bot._log("Gate %s: guna laluan A* kongsi ke pintu permanen di (%.0f, %.0f)." % [label, gate.global_position.x, gate.global_position.y])
			var ok_k: bool = await nav_k.lintas_pintu(Vector2.INF, not ke_angkasa, 20.0)
			var pos_k: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else gate.global_position
			if ok_k and _keadaan_gate_ok(ke_angkasa, gate):
				bot._log("Gate %s: berjaya pos=(%.0f, %.0f)." % [label, pos_k.x, pos_k.y])
				_simpan_gate_utama(gate)
				return true
			bot._log("Gate %s: GAGAL lalu pintu permanen kongsi; pos=(%.0f, %.0f); cuba laluan gate alternatif." % [label, pos_k.x, pos_k.y])
			_lepas_input()
			await bot.get_tree().physics_frame
		# Jangan berhenti di sini: teruskan ke laluan klik gate di bawah.
	bot._log("Gate %s: mula (gate utama %.0f, %.0f)." % [label, gate.global_position.x, gate.global_position.y])
	var calon := _calon_titik_gate(ke_angkasa, gate)
	var jarak_mula: float = bot._pemain.global_position.distance_to(gate.global_position)
	var akhir_total := Time.get_ticks_msec() + int(maxf(40000.0, jarak_mula * 80.0 + 30000.0))
	var percubaan := 0
	var gate_digunakan := false
	while Time.get_ticks_msec() < akhir_total and not _keadaan_gate_ok(ke_angkasa, gate):
		if _dibatalkan(gen):
			_lepas_input()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			_lepas_input()
			return false
		if bot.bot_pulih != null and bot.bot_pulih.has_method("_perlu_respawn") and bool(bot.bot_pulih.call("_perlu_respawn")):
			_lepas_input()
			return false
		if bot.tenaga() <= 0.0:
			_lepas_input()
			bot._log("Gate %s: tenaga kosong; gagal menghampiri gate." % label)
			return false
		if _gate_dalam_julat(gate):
			break
		percubaan += 1
		var ct: Vector2 = calon[(percubaan - 1) % calon.size()]
		var pos: Vector2 = bot._pemain.global_position
		bot._log("Gate %s: cuba #%d ke (%.0f, %.0f) dari (%.0f, %.0f) jarak=%.0f" % [
			label, percubaan, ct.x, ct.y, pos.x, pos.y, pos.distance_to(gate.global_position)])
		if bot.bot_nav_lombong != null:
			var maks_jalan: float = clampf(pos.distance_to(ct) * 0.06 + 10.0, 14.0, 50.0)
			await bot.bot_nav_lombong.jalan_grid(ct, 4.0, maks_jalan, "gate %s" % label, true)
		_lepas_input()
		await bot.get_tree().physics_frame
		if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
			break
		# Laluan alternatif: lalu celah/pintu BuildGrid dengan A* (guna pintu).
		if ke_angkasa and percubaan == 1 and bot.bot_nav_storage != null and bot.bot_nav_storage.has_method("laluan_keluar_alt"):
			await bot.bot_nav_storage.laluan_keluar_alt(ct, 8.0)
			_lepas_input()
			await bot.get_tree().physics_frame
			if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
				break
		if percubaan >= calon.size():
			if bot.bot_nav_lombong != null:
				await bot.bot_nav_lombong.jalan_ke(ct, 6.0, 8.0, "gate %s terus" % label)
			_lepas_input()
			await bot.get_tree().physics_frame
			if _keadaan_gate_ok(ke_angkasa, gate) or _gate_dalam_julat(gate):
				break
			if percubaan >= calon.size() + 2:
				break
	# Gate mesti diklik untuk melintas. Jika sudah sampai depan gate tetapi
	# belum pernah klik, klik dahulu; pengesahan berjaya tetap ikut posisi sahaja.
	if _gate_dalam_julat(gate) and (not _keadaan_gate_ok(ke_angkasa, gate) or not gate_digunakan):
		var pusat_klik: Vector2 = gate.global_position + Vector2(0.0, -8.0)
		var akhir_klik := Time.get_ticks_msec() + 6000
		while Time.get_ticks_msec() < akhir_klik:
			if _dibatalkan(gen) or bot._pemain == null or not is_instance_valid(bot._pemain):
				break
			if gate_digunakan and _keadaan_gate_ok(ke_angkasa, gate):
				break
			if bot.bot_input_lombong != null:
				await bot.bot_input_lombong.klik_dunia(pusat_klik)
			elif bot.bot_input_storage != null:
				await bot.bot_input_storage.klik_dunia(pusat_klik)
			gate_digunakan = true
			await bot._tunggu(0.15)
			if _keadaan_gate_ok(ke_angkasa, gate):
				break
			await bot.get_tree().physics_frame
	_lepas_input()
	await bot.get_tree().physics_frame
	var berjaya := _keadaan_gate_ok(ke_angkasa, gate)
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else Vector2.ZERO
	var state_akhir: String = bot._nama_state() if bot.has_method("_nama_state") else "?"
	if berjaya:
		bot._log("Gate %s: berjaya pos=(%.0f, %.0f) state=%s." % [label, pos_akhir.x, pos_akhir.y, state_akhir])
		_simpan_gate_utama(gate)
	else:
		if not _gate_dalam_julat(gate):
			bot._log("Gate %s: GAGAL capai kawasan gate utama (pos=(%.0f, %.0f) jarak=%.0f)." % [
				label, pos_akhir.x, pos_akhir.y, pos_akhir.distance_to(gate.global_position)])
		else:
			bot._log("Gate %s: GAGAL melintas gate utama; masih di pos=(%.0f, %.0f) state=%s." % [label, pos_akhir.x, pos_akhir.y, state_akhir])
	return berjaya

## Gate utama botbase secara khusus (untuk oksigen/base utama). Tidak
## mengelirukan base asteroid pemain sebagai base utama.
func pergi_ke_base_utama(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if _ada_gate_utama():
		return await _guna_gate_utama(ke_angkasa)
	return await pergi_dan_guna_gate(ke_angkasa)

## Sasaran storage yang berada di dalam asteroid (jika ada).
func _sasaran_asteroid(nav) -> Vector2:
	if nav == null or not nav.has_method("dalam_asteroid_fizik"):
		return Vector2.INF
	var sasaran: Vector2 = Vector2.INF
	if nav.has_method("sasaran_storage_dalam"):
		sasaran = nav.sasaran_storage_dalam()
	if sasaran != Vector2.INF and bool(nav.dalam_asteroid_fizik(sasaran)):
		return sasaran
	return Vector2.INF

func _masuk_asteroid(nav, sasaran: Vector2, pos_mula: Vector2) -> bool:
	bot._log("Gate masuk base asteroid: mula dari (%.0f, %.0f)." % [pos_mula.x, pos_mula.y])
	var ok := false
	if nav.has_method("jalan_masuk_asteroid"):
		ok = await nav.jalan_masuk_asteroid(sasaran, 45.0)
	await bot.get_tree().physics_frame
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position
	var berjaya: bool = ok and bool(nav.dalam_asteroid_fizik(pos_akhir))
	if berjaya:
		# Simpan titik/gate masuk asteroid supaya modul lain guna semula untuk keluar.
		simpan_pintu({"jenis": "asteroid", "pos": pos_akhir, "pusat": pos_akhir})
	var nama_state: String = bot._nama_state() if bot.has_method("_nama_state") else "?"
	bot._log("Gate masuk base asteroid: %s pos=(%.0f, %.0f) state=%s." % [
		"berjaya" if berjaya else "GAGAL", pos_akhir.x, pos_akhir.y, nama_state])
	return berjaya

func _titik_luar_asteroid(nav, pos_masuk: Vector2) -> Vector2:
	if nav == null or not nav.has_method("dalam_asteroid_fizik"):
		return Vector2.INF
	if not bool(nav.dalam_asteroid_fizik(pos_masuk)):
		return pos_masuk
	var pusat := Vector2.ZERO
	if nav.has_method("pusat_asteroid"):
		pusat = nav.pusat_asteroid()
	var arah := pos_masuk - pusat
	if arah.length() < 1.0:
		arah = Vector2.RIGHT
	arah = arah.normalized()
	for i in range(1, 48):
		var c: Vector2 = pos_masuk + arah * (float(i) * 8.0)
		if not bool(nav.dalam_asteroid_fizik(c)):
			return c + arah * 40.0
	return Vector2.INF

func _keluar_via_asteroid(nav, pos_mula: Vector2, guna_semasa: bool = false) -> bool:
	var pos_masuk: Vector2 = _pintu_terakhir.get("pos", Vector2.INF)
	if guna_semasa or pos_masuk == Vector2.INF:
		pos_masuk = pos_mula
	if nav.has_method("dalam_asteroid_fizik") and not bool(nav.dalam_asteroid_fizik(pos_masuk)):
		return false
	var tujuan := _titik_luar_asteroid(nav, pos_masuk)
	if tujuan == Vector2.INF:
		return false
	bot._log("Gate keluar base asteroid: guna semula titik masuk (%.0f, %.0f) ke luar (%.0f, %.0f)." % [
		pos_masuk.x, pos_masuk.y, tujuan.x, tujuan.y])
	var jarak: float = pos_mula.distance_to(tujuan)
	var maks: float = clampf(jarak / 10.0 + 15.0, 20.0, 160.0)
	var ok := false
	if nav.has_method("pergi_ke"):
		ok = await nav.pergi_ke(tujuan, {"mod": "fizik", "julat": 8.0, "maks": maks, "label": "keluar base asteroid"})
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		ok = not bool(nav.dalam_asteroid_fizik(bot._pemain.global_position))
	_lepas_input()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null and is_instance_valid(bot._pemain) else pos_mula
	var keluar: bool = not bool(nav.dalam_asteroid_fizik(pos_akhir))
	bot._log("Gate keluar base asteroid: %s pos=(%.0f, %.0f)." % [
		"berjaya" if keluar else "GAGAL", pos_akhir.x, pos_akhir.y])
	return keluar

func pergi_dan_guna_gate(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	# Base asteroid pemain: masuk dari angkasa dengan terbang ke asteroid, bukan
	# melalui gate utama botbase (yang membawa ke dalam base utama).
	if not ke_angkasa and bot.bot_nav_storage != null:
		var nav = bot.bot_nav_storage
		if nav.has_method("dalam_asteroid_fizik"):
			var pos0: Vector2 = bot._pemain.global_position
			if bool(nav.dalam_asteroid_fizik(pos0)):
				return true
			# Jika sudah dalam bilik base utama (posisi), tidak perlu masuk asteroid.
			if _ada_gate_utama() and _dalam_bilik_gate(bot._gate):
				return true
			var sasaran := _sasaran_asteroid(nav)
			if sasaran != Vector2.INF:
				return await _masuk_asteroid(nav, sasaran, pos0)
	# Botbase utama: laluan ke gate Doorway sebenar (bukan pintu BuildGrid).
	if _ada_gate_utama():
		return await _guna_gate_utama(ke_angkasa)
	# Tiada gate utama sah: guna lintas pintu 4 arah enjin nav.
	cari_gate()
	var nav = bot.bot_nav_storage
	if nav == null:
		return false
	var pos_mula: Vector2 = bot._pemain.global_position
	var di_dalam_fiz: bool = nav.dalam_base_fizikal(pos_mula)
	var di_asteroid: bool = nav.has_method("dalam_asteroid_fizik") and bool(nav.dalam_asteroid_fizik(pos_mula))
	var label := "keluar base" if ke_angkasa else "masuk base"
	if ke_angkasa:
		if not di_dalam_fiz and not di_asteroid:
			bot._log("Gate %s: bot sudah di luar base fizikal." % label)
			return true
		# Base asteroid: guna semula titik/gate masuk yang terakhir berjaya.
		if di_asteroid and _info_pintu_sah(_pintu_terakhir) and str(_pintu_terakhir.get("jenis", "")) == "asteroid":
			if await _keluar_via_asteroid(nav, pos_mula):
				return true
			bot._log("Gate %s: laluan titik masuk asteroid gagal; cuba semasa." % label)
	else:
		if di_dalam_fiz:
			bot._log("Gate %s: bot sudah dalam base fizikal." % label)
			return true
	bot._log("Gate %s: mula (fasa pintu 4 arah)." % label)
	var sasaran: Vector2 = Vector2.INF
	if not ke_angkasa:
		sasaran = nav.sasaran_storage_dalam()
	var pilihan := Vector2.INF
	if _info_pintu_sah(_pintu_terakhir) and str(_pintu_terakhir.get("jenis", "")) != "asteroid":
		pilihan = _pintu_terakhir.get("pusat", Vector2.INF)
	var ok: bool = await nav.lintas_pintu(sasaran, not ke_angkasa, 16.0, pilihan)
	var guna_fallback_asteroid := false
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		# Cuba laluan alternatif melalui pintu/celah sebelum menyerah.
		bot._log("Gate %s: cuba laluan alternatif." % label)
		if ke_angkasa and nav.has_method("laluan_keluar_alt"):
			var sasaran_alt: Vector2 = sasaran if sasaran != Vector2.INF else pos_mula
			if di_asteroid and sasaran == Vector2.INF:
				var t_luar: Vector2 = _titik_luar_asteroid(nav, pos_mula)
				if t_luar != Vector2.INF:
					sasaran_alt = t_luar
			ok = await nav.laluan_keluar_alt(sasaran_alt, 8.0)
		if not ok:
			ok = await nav.lintas_pintu(sasaran, not ke_angkasa, 12.0, pilihan)
	var cuba_fallback_asteroid := false
	if not ok and ke_angkasa and di_asteroid and bot._pemain != null and is_instance_valid(bot._pemain):
		# Tiada pintu binaan/laluan grid dari titik masuk asteroid: keluar
		# ikut arah keluar asteroid dari posisi semasa.
		bot._log("Gate %s: tiada pintu binaan; cuba keluar ikut arah asteroid." % label)
		cuba_fallback_asteroid = true
		ok = await _keluar_via_asteroid(nav, pos_mula, true)
		guna_fallback_asteroid = ok
	if ok and not guna_fallback_asteroid:
		var info_p: Dictionary = nav.pintu_semasa() if nav.has_method("pintu_semasa") else {}
		if not info_p.is_empty():
			var simpan: Dictionary = info_p.duplicate(false)
			simpan["jenis"] = "pintu"
			simpan_pintu(simpan)
	if bot.bot_input_storage != null:
		bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null else pos_mula
	var di_dalam_akhir: bool = nav.dalam_base_fizikal(pos_akhir)
	var berjaya: bool = (not di_dalam_akhir) if ke_angkasa else di_dalam_akhir
	if cuba_fallback_asteroid:
		berjaya = berjaya and ok
	if not berjaya and nav.has_method("debug_selesai_pintu"):
		nav.debug_selesai_pintu()
	bot._log("Gate %s: %s pos=(%.0f, %.0f) dalam_base=%s" % [
		label, "berjaya" if berjaya else "GAGAL", pos_akhir.x, pos_akhir.y, str(di_dalam_akhir)])
	return berjaya

func titik_luar_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_luar_pintu(bot.bot_nav_storage.sasaran_storage_dalam())

func titik_dalam_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_dalam_pintu(bot.bot_nav_storage.sasaran_storage_dalam())
