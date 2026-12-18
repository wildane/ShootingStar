extends RefCounted

var bot: Node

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
	while Time.get_ticks_msec() < akhir:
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

func pergi_dan_guna_gate(ke_angkasa: bool) -> void:
	if bot._gate == null or not is_instance_valid(bot._gate):
		cari_gate()
	if bot._gate == null or bot._pemain == null:
		return
	if not ke_angkasa and bot._di_base():
		bot._log("Bot dalam base; keluar ke angkasa dulu sebelum masuk semula.")
		await pergi_dan_guna_gate(true)
		if bot._di_base():
			return
		if bot._gate == null or not is_instance_valid(bot._gate):
			cari_gate()
		if bot._gate == null or bot._pemain == null:
			return
	var label := "keluar ke angkasa" if ke_angkasa else "masuk ke base"
	var sasaran_gate: Vector2 = Vector2(141.0, 196.0) if ke_angkasa else Vector2(141.0, 160.0)
	bot._log("Gate %s: grid ke (%.0f, %.0f)" % [label, sasaran_gate.x, sasaran_gate.y])
	var akhir_total := Time.get_ticks_msec() + 25000
	var sasaran_senarai: Array = [sasaran_gate]
	if ke_angkasa:
		sasaran_senarai += bot.CALON_GATE_BASE
	else:
		sasaran_senarai += bot.CALON_GATE_ANGKASA
	var percubaan := 0
	for ct in sasaran_senarai:
		if bot._gate == null or not is_instance_valid(bot._gate) or bot._pemain == null:
			return
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_lombong.lepas_semua_wasd()
			return
		if bot.tenaga() <= 0.0:
			bot.bot_input_lombong.lepas_semua_wasd()
			bot._log("Gate %s: tenaga kosong; berhenti cuba gate." % label)
			return
		if bool(bot._gate.get("player_in_range")):
			break
		if Time.get_ticks_msec() >= akhir_total:
			bot._log("Gate %s: masa habis, berhenti cuba." % label)
			break
		percubaan += 1
		var jarak_gate: float = bot._pemain.global_position.distance_to(ct)
		var julat_masa := 12.0 if jarak_gate < 120.0 else 20.0
		bot._log("Gate %s: cuba #%d ke (%.0f,%.0f) dari (%.0f,%.0f) jarak=%.0f" % [label, percubaan, ct.x, ct.y, bot._pemain.global_position.x, bot._pemain.global_position.y, jarak_gate])
		await bot.bot_nav_lombong.jalan_grid(ct, 4.0, julat_masa, "gate %s" % label, true)
		bot.bot_input_lombong.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		await bot.get_tree().physics_frame
		if bot.tenaga() <= 0.0:
			bot._log("Gate %s: tenaga kosong selepas cuba; berhenti." % label)
			return
		bot._log("Gate %s: selepas cuba #%d pos=(%.0f,%.0f) in_range=%s" % [label, percubaan, bot._pemain.global_position.x, bot._pemain.global_position.y, str(bot._gate.get("player_in_range"))])
		# Jika masih jauh, jangan buang masa pada titik tengah/calon lain; cuba terus ke sasaran utama.
		if not bool(bot._gate.get("player_in_range")) and bot._pemain != null and bot._pemain.global_position.distance_to(ct) > 120.0:
			continue
		if not bool(bot._gate.get("player_in_range")) and bot._pemain != null and bot._pemain.global_position.distance_to(ct) > 30.0:
			var tengah: Vector2 = bot._pemain.global_position.lerp(ct, 0.5)
			bot._log("Gate %s: cuba titik tengah (%.0f,%.0f)" % [label, tengah.x, tengah.y])
			await bot.bot_nav_lombong.jalan_grid(tengah, 6.0, 8.0, "gate tengah %s" % label, true)
			bot.bot_input_lombong.lepas_semua_wasd()
			await bot.get_tree().physics_frame
	if not bool(bot._gate.get("player_in_range")):
		bot._log("Gagal capai Area2D gate (%s) di (%.0f, %.0f) state=%s in_range=%s" % [
			label, bot._pemain.global_position.x, bot._pemain.global_position.y, bot._nama_state(), str(bot._gate.get("player_in_range"))])
		bot._log("Gate %s: akan cuba semula kitaran seterusnya (tiada teleport)." % label)
		return
	await bot.get_tree().physics_frame
	var pos_sebelum: Vector2 = bot._pemain.global_position
	var pusat_klik: Vector2 = bot._gate.global_position + Vector2(0.0, -8.0)
	var akhir: int = Time.get_ticks_msec() + 6000
	var berjaya := false
	while Time.get_ticks_msec() < akhir:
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
		var label_teleport := "keluar ke angkasa" if pos_sebelum.y > bot._gate.global_position.y else "masuk ke base"
		bot._log("GATE digunakan (%s): (%.0f, %.0f) -> (%.0f, %.0f) state=%s" % [
			label_teleport, pos_sebelum.x, pos_sebelum.y, bot._pemain.global_position.x,
			bot._pemain.global_position.y, bot._nama_state()])
	else:
		bot._log("Klik gate tiada kesan (%s); posisi masih (%.0f, %.0f) state=%s in_range=%s" % [
			label, bot._pemain.global_position.x, bot._pemain.global_position.y,
			bot._nama_state(), str(bot._gate.get("player_in_range"))])
	await bot.get_tree().physics_frame