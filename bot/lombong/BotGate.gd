extends RefCounted

var bot: Node

func _init(b: Node) -> void:
	bot = b

func _gen_bot() -> int:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return int(bot.get("_generasi_teleport"))
	return 0

func _dibatalkan(gen: int) -> bool:
	if bot != null and is_instance_valid(bot) and "_generasi_teleport" in bot:
		return gen != int(bot.get("_generasi_teleport"))
	return false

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

func titik_gate(ke_angkasa: bool) -> Vector2:
	if ke_angkasa:
		return bot.TITIK_GATE_BASE
	return bot.TITIK_GATE_ANGKASA

func waypoint_gate(ke_angkasa: bool) -> Array:
	if ke_angkasa:
		var pos: Vector2 = bot._pemain.global_position if bot._pemain != null else Vector2(141, 220)
		var laluan: Array = []
		if pos.y < 190.0:
			var sisi_x := 120.0 if pos.x <= 141.0 else 162.0
			laluan.append(Vector2(sisi_x, pos.y))
			laluan.append(Vector2(sisi_x, 210.0))
		if pos.x > 160.0:
			laluan.append(Vector2(160.0, maxf(pos.y, 215.0)))
			laluan.append(Vector2(141.0, 225.0))
		elif pos.x < 122.0:
			laluan.append(Vector2(122.0, maxf(pos.y, 215.0)))
			laluan.append(Vector2(141.0, 225.0))
		else:
			laluan.append(Vector2(141.0, 225.0))
		laluan.append(Vector2(141.0, 206.0))
		laluan.append(Vector2(141.0, 197.0))
		return laluan
	var pos2: Vector2 = bot._pemain.global_position if bot._pemain != null else Vector2(141, 120)
	var laluan2: Array = []
	var di_poket_kanan: bool = pos2.x > 195.0 and pos2.y > 170.0
	var di_poket_kiri: bool = pos2.x < 85.0 and pos2.y > 170.0
	var di_bawah_dinding: bool = pos2.y > 290.0 and pos2.x > 55.0 and pos2.x < 235.0
	var di_sealed: bool = pos2.y > 285.0 and pos2.x > 78.0 and pos2.x < 202.0
	if di_sealed or di_bawah_dinding or di_poket_kanan or di_poket_kiri or pos2.y > 186.0:
		var x_sisi := 245.0 if (di_poket_kanan or pos2.x >= 141.0) else 35.0
		if di_poket_kiri:
			x_sisi = 35.0
		if di_sealed:
			laluan2.append(Vector2(pos2.x, 345.0))
			laluan2.append(Vector2(x_sisi, 345.0))
		elif di_bawah_dinding:
			laluan2.append(Vector2(x_sisi, clampf(pos2.y, 295.0, 360.0)))
		if not di_sealed and not di_bawah_dinding and (pos2.x > 200.0 or pos2.x < 80.0):
			laluan2.append(Vector2(x_sisi, pos2.y))
		laluan2.append(Vector2(x_sisi, 120.0))
		laluan2.append(Vector2(141.0, 120.0))
	elif absf(pos2.x - 141.0) > 28.0:
		var y_selamat := minf(pos2.y, 140.0)
		laluan2.append(Vector2(pos2.x, y_selamat))
		laluan2.append(Vector2(141.0, y_selamat))
	laluan2.append(Vector2(141.0, 145.0))
	laluan2.append(Vector2(141.0, 158.0))
	laluan2.append(Vector2(141.0, 160.0))
	return laluan2

func jalan_ke_waypoint(sasaran: Vector2, julat: float = 5.0, maks_saat: float = 6.0, label: String = "") -> bool:
	if bot._pemain == null:
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var sisi: int = 1
	var jejak: Vector2 = bot._pemain.global_position
	var masa_jejak: int = Time.get_ticks_msec()
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		var arah_sasar: Vector2 = (sasaran - pos).normalized()
		var gerak: float = float(await bot.bot_nav_lombong.gerak_arah(arah_sasar, 0.12))
		pos = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		if gerak >= 1.5:
			if Time.get_ticks_msec() - masa_jejak >= 900:
				jejak = pos
				masa_jejak = Time.get_ticks_msec()
			continue
		bot.bot_input_lombong.lepas_semua_wasd()
		var berjaya := false
		for s_dir in [sisi, -sisi]:
			var sisi_arah := Vector2(-arah_sasar.y, arah_sasar.x) * float(s_dir)
			for langkah in [sisi_arah, sisi_arah + arah_sasar * 0.4, arah_sasar.rotated(0.8 * float(s_dir)), arah_sasar.rotated(-0.8 * float(s_dir))]:
				if langkah.length() < 0.01:
					continue
				var calon: Vector2 = (langkah as Vector2).normalized()
				if bot.bot_nav_lombong.halangan_di(pos + calon * 12.0):
					continue
				var g2: float = float(await bot.bot_nav_lombong.gerak_arah(calon, 0.18))
				pos = bot._pemain.global_position
				if pos.distance_to(sasaran) <= julat:
					bot.bot_input_lombong.lepas_semua_wasd()
					return true
				if g2 >= 1.5:
					berjaya = true
					sisi = int(s_dir)
					break
			if berjaya:
				break
		if not berjaya:
			var undur := -arah_sasar
			await bot.bot_nav_lombong.gerak_arah(undur, 0.12)
		if Time.get_ticks_msec() - masa_jejak >= 1200:
			if bot._pemain.global_position.distance_to(jejak) < 4.0:
				sisi = -sisi
				bot._log("Sangkut ke waypoint %s di (%.0f, %.0f); tukar sisi." % [nama, pos.x, pos.y])
			jejak = bot._pemain.global_position
			masa_jejak = Time.get_ticks_msec()
	bot.bot_input_lombong.lepas_semua_wasd()
	return bot._pemain != null and bot._pemain.global_position.distance_to(sasaran) <= julat + 4.0


func adalah_botbase() -> bool:
	# Botbase ialah base asal: ada gate Doorway dan perabot neutral
	# (smelter neutral + charging station). Base player tiada perkara ini.
	if bot._level == null or not is_instance_valid(bot._level):
		return false
	var doorway: Node = bot._level.get_node_or_null("Y_Sort_Container/Doorway")
	var charging: Node = bot._level.get_node_or_null("Y_Sort_Container/ChargingStationNeutral")
	var smelter: Node = bot._level.get_node_or_null("Y_Sort_Container/SmelterNeutral")
	return doorway != null and is_instance_valid(doorway) and ((charging != null and is_instance_valid(charging)) or (smelter != null and is_instance_valid(smelter)))

func _bot_di_botbase() -> bool:
	# True bila bot berada di dalam/sekitar base utama bot, bukan base pemain di asteroid.
	if not adalah_botbase():
		return false
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return true
	var pos: Vector2 = bot._pemain.global_position
	# Kotak base utama (dengan margin kecil).
	if pos.x >= bot.KOTAK_BASE_MIN.x - 40.0 and pos.x <= bot.KOTAK_BASE_MAKS.x + 40.0 and pos.y >= bot.KOTAK_BASE_MIN.y - 60.0 and pos.y <= bot.KOTAK_BASE_MAKS.y + 60.0:
		return true
	# Dekat gate utama.
	if bot._gate != null and is_instance_valid(bot._gate) and pos.distance_to(bot._gate.global_position) < 180.0:
		return true
	return false

func _cari_pintu_base() -> Dictionary:
	# Dalam botbase, jangan pilih tile pintu BuildGrid; masuk guna gate utama.
	if _bot_di_botbase():
		bot._log("Botbase dikesan: guna gate utama, bukan tile pintu BuildGrid.")
		return {"ada": false, "pusat": Vector2(141.0, 108.0)}
	# Cari tile pintu BuildGrid (jenis 2) yang paling dekat dengan laluan base utama.
	# Jika tiada, guna kedudukan pintu tetap di tengah dinding atas base.
	var bg: Node2D = null
	if bot._level != null and is_instance_valid(bot._level):
		bg = bot._level.get_node_or_null("BuildGrid") as Node2D
	var calon_terbaik := Vector2.ZERO
	var ada := false
	var jarak_terbaik := 999999.0
	var rujukan := Vector2(141.0, 176.0)
	if bg != null and bg.has_method("_tengah_sel"):
		var tile: Dictionary = bg.get("_tile")
		if tile != null:
			for g in tile.keys():
				if int(tile[g]) != 2:
					continue
				var pusat: Vector2 = bg.to_global(bg.call("_tengah_sel", g))
				# Utamakan pintu dekat kawasan base utama.
				var jarak := pusat.distance_to(rujukan)
				if not ada or jarak < jarak_terbaik:
					jarak_terbaik = jarak
					calon_terbaik = pusat
					ada = true
	if ada:
		return {"ada": true, "pusat": calon_terbaik}
	# Laluan tetap pintu base utama (tengah dinding atas base).
	return {"ada": false, "pusat": Vector2(141.0, 108.0)}

func _waypoint_pintu_base(ke_angkasa: bool) -> Array:
	# Waypoint tetap: luar pintu -> depan bukaan pintu -> dalam base.
	# Arah normal ditentukan oleh kedudukan pintu terhadap pusat base.
	var info := _cari_pintu_base()
	var pusat: Vector2 = info.get("pusat", Vector2(141.0, 108.0))
	var pusat_base := Vector2(141.0, 224.0)
	var normal: Vector2 = (pusat - pusat_base)
	if normal.length() < 1.0:
		normal = Vector2.UP
	normal = normal.normalized()
	var luar := pusat + normal * (-20.0)
	var depan := pusat + normal * (-12.0)
	var dalam := pusat + normal * (22.0)
	if ke_angkasa:
		# Keluar base: dalam -> depan pintu -> luar.
		return [dalam, depan, luar]
	# Masuk base: luar -> depan pintu -> dalam.
	return [luar, depan, dalam]

func jalan_lurus_ke(sasaran: Vector2, julat: float = 6.0, maks_saat: float = 4.0, label: String = "") -> bool:
	# Gerak lurus ikut waypoint. Tiada wall-following dan tiada A*.
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var nama: String = label if label != "" else "(%.0f, %.0f)" % [sasaran.x, sasaran.y]
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_lombong.lepas_semua_wasd()
			return true
		var arah: Vector2 = (sasaran - pos).normalized()
		var kunci: Array = bot.bot_input_lombong.kunci_arah_lapan(arah)
		bot.bot_input_lombong.tekan_wasd(kunci)
		await bot.get_tree().physics_frame
	bot.bot_input_lombong.lepas_semua_wasd()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 4.0

func _lalu_pintu_base(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var gen := _gen_bot()
	var label := "keluar base" if ke_angkasa else "masuk base"
	var wp: Array = _waypoint_pintu_base(ke_angkasa)
	var nama_wp := ["luar pintu", "depan pintu", "dalam base"]
	if ke_angkasa:
		nama_wp = ["dalam base", "depan pintu", "luar pintu"]
	bot._log("Pintu base %s: waypoint tetap %d titik" % [label, wp.size()])
	for i in range(wp.size()):
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return false
		var sasaran: Vector2 = wp[i]
		var nama: String = nama_wp[i]
		# Langkau waypoint yang sudah dilepasi/jauh tidak perlu.
		if i == 0:
			var d0: float = bot._pemain.global_position.distance_to(sasaran)
			# Jika sudah lebih dekat ke waypoint 2, teruskan.
			if wp.size() > 1 and bot._pemain.global_position.distance_to(wp[1]) < d0:
				continue
		bot._log("Pintu base %s: pergi ke %s (%.0f, %.0f) dari (%.0f, %.0f)" % [
			label, nama, sasaran.x, sasaran.y, bot._pemain.global_position.x, bot._pemain.global_position.y])
		var ok := false
		# Untuk waypoint jauh (luar pintu), guna jalan_grid supaya sampai ke kawasan pintu.
		# Untuk depan pintu dan dalam base, guna jalan lurus (tanpa A*/wall-following).
		if nama == "luar pintu":
			ok = await bot.bot_nav_lombong.jalan_grid(sasaran, 10.0, 18.0, "pintu %s %s" % [nama, label], false)
			if not ok:
				ok = await jalan_lurus_ke(sasaran, 10.0, 4.0, "pintu %s %s" % [nama, label])
		else:
			# Dekati pintu perlahan-lahan: bagi masa pintu auto buka.
			ok = await jalan_lurus_ke(sasaran, 6.0, 5.0, "pintu %s %s" % [nama, label])
			if not ok and nama == "depan pintu":
				# Cuba sekali lagi dengan berhenti sekejap dekat pintu.
				await bot._tunggu(0.2)
				ok = await jalan_lurus_ke(sasaran, 8.0, 4.0, "pintu %s %s cuba2" % [nama, label])
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		if not ok:
			bot._log("Pintu base %s: gagal sampai %s, pos=(%.0f, %.0f)" % [
				label, nama, bot._pemain.global_position.x, bot._pemain.global_position.y])
			# Jangan putus asa di waypoint pertama; cuba terus ke depan pintu.
			if nama == "luar pintu":
				continue
			return false
		# Lepas sampai depan pintu, tunggu sebentar supaya pintu auto buka.
		if nama == "depan pintu":
			await bot._tunggu(0.25)
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	# Berjaya jika posisi sudah melintas sisi pintu.
	var pusat := Vector2(141.0, 176.0)
	var info2 := _cari_pintu_base()
	if info2.get("ada", false):
		pusat = info2.get("pusat", pusat)
	var sisi_betul: bool = false
	if ke_angkasa:
		sisi_betul = pos_akhir.y < pusat.y - 8.0
	else:
		sisi_betul = pos_akhir.y > pusat.y + 8.0
	# Jika sudah di sisi betul tetapi state game belum tukar, guna Doorway teleport
	# yang sedia ada (game logic) supaya state konsisten.
	if sisi_betul and (bot._di_base() == ke_angkasa):
		if bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")):
			var pos_sebelum: Vector2 = bot._pemain.global_position
			var pusat_klik: Vector2 = bot._gate.global_position + Vector2(0.0, -8.0)
			await bot.bot_input_lombong.klik_dunia(pusat_klik)
			await bot._tunggu(0.2)
			if bot._pemain != null and bot._pemain.global_position.distance_to(pos_sebelum) > 20.0:
				bot._log("Pintu base %s: state diselaraskan melalui Doorway." % label)
	var berjaya: bool = (bot._di_base() != ke_angkasa) or sisi_betul
	bot._log("Pintu base %s: selesai pos=(%.0f, %.0f) state=%s base=%s sisi_betul=%s" % [
		label, pos_akhir.x, pos_akhir.y, bot._nama_state(), str(bot._di_base()), str(sisi_betul)])
	return berjaya

func _keluar_via_doorway() -> void:
	# Base player/asteroid: keluar melalui pintu BuildGrid secara adaptif.
	if not _bot_di_botbase():
		if bot.bot_gate_storage != null and bot.bot_gate_storage.has_method("pergi_dan_guna_gate"):
			await bot.bot_gate_storage.pergi_dan_guna_gate(true)
			return
		await _lalu_pintu_base(true)
		return
	if bot._gate == null or not is_instance_valid(bot._gate):
		cari_gate()
	if bot._gate == null or bot._pemain == null:
		return
	var akhir_total := Time.get_ticks_msec() + 20000
	var percubaan := 0
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir_total:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot.tenaga() <= 0.0:
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bool(bot._gate.get("player_in_range")):
			break
		percubaan += 1
		var ct := Vector2(141.0, 196.0)
		var jarak_gate: float = bot._pemain.global_position.distance_to(ct)
		var julat_masa := 12.0 if jarak_gate < 120.0 else 18.0
		bot._log("Gate keluar: cuba #%d ke (141,196) dari (%.0f,%.0f) jarak=%.0f" % [percubaan, bot._pemain.global_position.x, bot._pemain.global_position.y, jarak_gate])
		await bot.bot_nav_lombong.jalan_grid(ct, 4.0, julat_masa, "gate keluar", true)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		await bot.get_tree().physics_frame
	if not bool(bot._gate.get("player_in_range")):
		for ct2 in bot.CALON_GATE_BASE:
			if bool(bot._gate.get("player_in_range")):
				break
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return
			await bot.bot_nav_lombong.jalan_grid(ct2, 4.0, 8.0, "gate keluar calon", true)
			bot.bot_input_lombong.lepas_semua_wasd()
			await bot.get_tree().physics_frame
	if not bool(bot._gate.get("player_in_range")):
		bot._log("Gate keluar: gagal capai Area2D gate.")
		return
	await bot.get_tree().physics_frame
	var pos_sebelum: Vector2 = bot._pemain.global_position
	var pusat_klik: Vector2 = bot._gate.global_position + Vector2(0.0, -8.0)
	var akhir: int = Time.get_ticks_msec() + 6000
	var berjaya := false
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		await bot.bot_input_lombong.klik_dunia(pusat_klik)
		await bot._tunggu(0.15)
		if bot._pemain.global_position.distance_to(pos_sebelum) > 40.0:
			berjaya = true
			break
		await bot.get_tree().physics_frame
	if berjaya:
		bot._log("GATE digunakan (keluar ke angkasa): (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			pos_sebelum.x, pos_sebelum.y, bot._pemain.global_position.x, bot._pemain.global_position.y, bot._nama_state()])
	else:
		bot._log("Klik gate tiada kesan (keluar); posisi masih (%.0f, %.0f)" % [bot._pemain.global_position.x, bot._pemain.global_position.y])

func _masuk_via_pintu_doorway() -> void:
	# Base player/asteroid: masuk melalui pintu BuildGrid secara adaptif.
	if not _bot_di_botbase():
		if bot.bot_gate_storage != null and bot.bot_gate_storage.has_method("pergi_dan_guna_gate"):
			await bot.bot_gate_storage.pergi_dan_guna_gate(false)
			return
		await _lalu_pintu_base(false)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		return
	bot._log("Botbase: masuk terus melalui gate utama (141,160).")
	bot.bot_input_lombong.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	if bot._gate == null or not is_instance_valid(bot._gate):
		cari_gate()
	if bot._gate == null or bot._pemain == null:
		return
	var akhir_total := Time.get_ticks_msec() + 20000
	var percubaan := 0
	var gen := _gen_bot()
	while Time.get_ticks_msec() < akhir_total:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot.tenaga() <= 0.0:
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bool(bot._gate.get("player_in_range")):
			break
		percubaan += 1
		var ct := Vector2(141.0, 160.0)
		var jarak_gate: float = bot._pemain.global_position.distance_to(ct)
		var julat_masa := 12.0 if jarak_gate < 120.0 else 18.0
		bot._log("Gate masuk: cuba #%d ke (141,160) dari (%.0f,%.0f) jarak=%.0f" % [percubaan, bot._pemain.global_position.x, bot._pemain.global_position.y, jarak_gate])
		await bot.bot_nav_lombong.jalan_grid(ct, 4.0, julat_masa, "gate masuk", true)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		await bot.get_tree().physics_frame
	if not bool(bot._gate.get("player_in_range")):
		for ct2 in bot.CALON_GATE_ANGKASA:
			if bool(bot._gate.get("player_in_range")):
				break
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return
			await bot.bot_nav_lombong.jalan_grid(ct2, 4.0, 8.0, "gate masuk calon", true)
			bot.bot_input_lombong.lepas_semua_wasd()
			await bot.get_tree().physics_frame
	if not bool(bot._gate.get("player_in_range")):
		bot._log("Gate masuk: gagal capai Area2D gate.")
		return
	await bot.get_tree().physics_frame
	var pos_sebelum: Vector2 = bot._pemain.global_position
	var pusat_klik: Vector2 = bot._gate.global_position + Vector2(0.0, -8.0)
	var akhir: int = Time.get_ticks_msec() + 6000
	var berjaya := false
	while Time.get_ticks_msec() < akhir:
		if _dibatalkan(gen):
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		await bot.bot_input_lombong.klik_dunia(pusat_klik)
		await bot._tunggu(0.15)
		if bot._pemain.global_position.distance_to(pos_sebelum) > 40.0:
			berjaya = true
			break
		await bot.get_tree().physics_frame
	if berjaya:
		bot._log("GATE digunakan (masuk ke base): (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			pos_sebelum.x, pos_sebelum.y, bot._pemain.global_position.x, bot._pemain.global_position.y, bot._nama_state()])
	else:
		bot._log("Klik gate tiada kesan (masuk); posisi masih (%.0f, %.0f)" % [bot._pemain.global_position.x, bot._pemain.global_position.y])

func pergi_dan_guna_gate(ke_angkasa: bool) -> void:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return
	# Satu aliran gate: BotGateStorage urus gate utama (klik Doorway + tunggu
	# state bertukar) dan base asteroid. Tiada lagi dua pelaksanaan berasingan.
	if bot.bot_gate_storage != null and bot.bot_gate_storage.has_method("pergi_dan_guna_gate"):
		await bot.bot_gate_storage.pergi_dan_guna_gate(ke_angkasa)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		return
	if not ke_angkasa and bot._di_base():
		bot._log("Bot sudah dalam base; tidak perlu masuk.")
		return
	if ke_angkasa and not bot._di_base():
		bot._log("Bot sudah di luar base; tidak perlu keluar.")
		return
	var label := "keluar base" if ke_angkasa else "masuk base"
	bot._log("Gate %s: mula" % label)
	if ke_angkasa:
		await _keluar_via_doorway()
	else:
		await _masuk_via_pintu_doorway()
	bot.bot_input_lombong.lepas_semua_wasd()
	await bot.get_tree().physics_frame


