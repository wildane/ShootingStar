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
	# Klasifikasi adaptif: dalam base jika semua 8 arah kena halangan layer 2.
	var ruang := _ruang_fizik()
	if ruang == null:
		return bot._di_base()
	var exclude: Array = []
	if bot._pemain is CollisionObject2D:
		exclude.append((bot._pemain as CollisionObject2D).get_rid())
	if bot._gate is CollisionObject2D:
		exclude.append((bot._gate as CollisionObject2D).get_rid())
	var arah8: Array = [
		Vector2.UP, Vector2(1, -1).normalized(), Vector2.RIGHT, Vector2(1, 1).normalized(),
		Vector2.DOWN, Vector2(-1, 1).normalized(), Vector2.LEFT, Vector2(-1, -1).normalized(),
	]
	for arah in arah8:
		var q := PhysicsRayQueryParameters2D.create(c, c + (arah as Vector2) * 300.0, 2)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		q.exclude = exclude
		if ruang.intersect_ray(q).is_empty():
			return false
	return true

func _calon_pintu() -> Array:
	var hasil: Array = []
	var lihat: Dictionary = {}
	# Pintu sebenar dari scene/group.
	for g in bot.get_tree().get_nodes_in_group("Pintu"):
		if g is Node2D and is_instance_valid(g):
			var k := str(int(round(g.global_position.x))) + "," + str(int(round(g.global_position.y)))
			if not lihat.has(k):
				lihat[k] = true
				hasil.append({"pusat": (g as Node2D).global_position, "node": g})
	if bot._gate != null and is_instance_valid(bot._gate):
		var k2 := str(int(round(bot._gate.global_position.x))) + "," + str(int(round(bot._gate.global_position.y)))
		if not lihat.has(k2):
			hasil.append({"pusat": bot._gate.global_position, "node": bot._gate})
	# Pintu tile BuildGrid (jenis 2) — data runtime, bukan hardcode posisi.
	var bg: Node2D = null
	if bot._level != null and is_instance_valid(bot._level):
		bg = bot._level.get_node_or_null("BuildGrid") as Node2D
	if bg != null and bg.has_method("_tengah_sel"):
		var tile: Dictionary = bg.get("_tile")
		if tile != null:
			for gk in tile.keys():
				if int(tile[gk]) != 2:
					continue
				var pusat: Vector2 = bg.to_global(bg.call("_tengah_sel", gk))
				var k3 := str(int(round(pusat.x))) + "," + str(int(round(pusat.y)))
				if not lihat.has(k3):
					lihat[k3] = true
					hasil.append({"pusat": pusat, "node": null})
	return hasil

func _dua_sisi(pusat: Vector2) -> Dictionary:
	# Cari pasangan titik dalam/luar pintu secara adaptif.
	# Cuba 4 paksi; pilih paksi yang memberi satu sisi "dalam base" dan satu "luar base".
	var terbaik: Dictionary = {"ok": false}
	var skor_terbaik := -999999.0
	var arah_calon: Array = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	for arah in arah_calon:
		for jarak in [16.0, 22.0, 28.0, 36.0]:
			var a: Vector2 = pusat + (arah as Vector2) * jarak
			var b: Vector2 = pusat - (arah as Vector2) * jarak
			var a_dalam := _dalam_base_raycast(a)
			var b_dalam := _dalam_base_raycast(b)
			if a_dalam == b_dalam:
				continue
			var dalam: Vector2 = a if a_dalam else b
			var luar: Vector2 = b if a_dalam else a
			# Pastikan titik boleh dilalui secara fizikal (tak dalam dinding).
			var dalam_ok: bool = not bot.bot_nav_storage.ada_halangan_di(dalam, bot.MASK_HALANGAN, 6.0)
			var luar_ok: bool = not bot.bot_nav_storage.ada_halangan_di(luar, bot.MASK_HALANGAN, 6.0)
			var skor := 0.0
			if dalam_ok:
				skor += 3.0
			if luar_ok:
				skor += 3.0
			# Pilih yang lebih dekat dengan posisi pemain semasa.
			if bot._pemain != null and is_instance_valid(bot._pemain):
				skor -= bot._pemain.global_position.distance_to(pusat) * 0.01
			# Utamakan paksi menegak (pintu biasa atas/bawah) sedikit sahaja, bukan hardcode.
			if absf(arah.y) > 0.5:
				skor += 0.1
			if skor > skor_terbaik:
				skor_terbaik = skor
				terbaik = {"ok": true, "pusat": pusat, "dalam": dalam, "luar": luar, "normal": arah if not a_dalam else -arah}
	# Jika tiada klasifikasi raycast jelas, cuba pakai walkability + jarak dari pemain.
	if not bool(terbaik.get("ok", false)):
		var dalam_fallback := pusat
		var luar_fallback := pusat
		var jumpa := false
		for arah2 in arah_calon:
			var a2: Vector2 = pusat + (arah2 as Vector2) * 24.0
			var b2: Vector2 = pusat - (arah2 as Vector2) * 24.0
			var a_ok2: bool = not bot.bot_nav_storage.ada_halangan_di(a2, bot.MASK_HALANGAN, 6.0)
			var b_ok2: bool = not bot.bot_nav_storage.ada_halangan_di(b2, bot.MASK_HALANGAN, 6.0)
			if a_ok2 and b_ok2:
				# Guna state semasa: sisi yang lebih "masuk" ialah yang lebih dekat ke pusat base semasa bot.
				if bot._di_base():
					dalam_fallback = a2 if bot._pemain != null and bot._pemain.global_position.distance_to(a2) < bot._pemain.global_position.distance_to(b2) else b2
					luar_fallback = b2 if dalam_fallback == a2 else a2
				else:
					luar_fallback = a2 if bot._pemain != null and bot._pemain.global_position.distance_to(a2) < bot._pemain.global_position.distance_to(b2) else b2
					dalam_fallback = b2 if luar_fallback == a2 else a2
				jumpa = true
				break
		terbaik = {"ok": jumpa, "pusat": pusat, "dalam": dalam_fallback, "luar": luar_fallback, "normal": Vector2.UP}
	return terbaik

func _pilih_pintu(ke_angkasa: bool) -> Dictionary:
	var calon := _calon_pintu()
	if calon.is_empty():
		return {"ok": false}
	var base_center: Vector2 = (bot.KOTAK_BASE_MIN + bot.KOTAK_BASE_MAKS) * 0.5
	var terbaik: Dictionary = {"ok": false}
	var skor_terbaik := -999999.0
	for c in calon:
		var pusat: Vector2 = c.get("pusat", Vector2.ZERO)
		var info := _dua_sisi(pusat)
		if not bool(info.get("ok", false)):
			continue
		var dalam: Vector2 = info.get("dalam", pusat)
		var luar: Vector2 = info.get("luar", pusat)
		# Tapis pintu palsu: sisi "dalam" mesti dekat pusat base.
		if dalam.distance_to(base_center) > 150.0:
			continue
		# Tapis: sisi dalam mesti lebih dekat ke pusat base berbanding sisi luar.
		if dalam.distance_to(base_center) >= luar.distance_to(base_center):
			continue
		var sisi_sasar: Vector2 = dalam if ke_angkasa else luar
		var sisi_akhir: Vector2 = luar if ke_angkasa else dalam
		var skor := 0.0
		# Boleh capai sisi mula?
		if bot._pemain != null and is_instance_valid(bot._pemain):
			var jarak: float = bot._pemain.global_position.distance_to(sisi_sasar)
			skor -= jarak * 0.02
			if bot.bot_nav_storage.boleh_capai(sisi_sasar):
				skor += 20.0
			# Bonus jika sisi akhir juga nampak boleh dicapai/dilalui.
			if not bot.bot_nav_storage.ada_halangan_di(sisi_akhir, bot.MASK_HALANGAN, 6.0):
				skor += 2.0
		# Bonus besar jika pintu dekat pusat base (pintu sebenar base).
		skor += (150.0 - dalam.distance_to(base_center)) * 0.1
		# Utamakan node pintu sebenar.
		if c.get("node", null) != null:
			skor += 5.0
		if skor > skor_terbaik:
			skor_terbaik = skor
			info["node"] = c.get("node", null)
			terbaik = info
	# Jika tiada yang boleh capai, pilih paling dekat.
	if not bool(terbaik.get("ok", false)) and not calon.is_empty():
		var c0: Dictionary = calon[0]
		var pusat0: Vector2 = c0.get("pusat", Vector2.ZERO)
		var info0 := _dua_sisi(pusat0)
		info0["node"] = c0.get("node", null)
		terbaik = info0
	return terbaik

func _jalan_ke_titik(sasaran: Vector2, julat: float, maks_saat: float, label: String) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if bot._pemain.global_position.distance_to(sasaran) <= julat:
		return true
	# Guna grid dulu (adaptif pada collision semasa), fallback ke gerak lurus.
	var ok: bool = await bot.bot_nav_storage.jalan_grid(sasaran, julat, maks_saat, label, false)
	if not ok:
		ok = await _jalan_lurus_ke(sasaran, julat, minf(4.0, maks_saat), label + " lurus")
	return ok

func _jalan_lurus_ke(sasaran: Vector2, julat: float = 6.0, maks_saat: float = 4.0, label: String = "") -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var akhir: int = Time.get_ticks_msec() + int(maks_saat * 1000.0)
	while Time.get_ticks_msec() < akhir:
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return false
		if bot.bot_pulih != null and bot.bot_pulih._perlu_respawn():
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		if bot.tenaga() <= 0.0:
			bot.bot_input_storage.lepas_semua_wasd()
			return false
		var pos: Vector2 = bot._pemain.global_position
		if pos.distance_to(sasaran) <= julat:
			bot.bot_input_storage.lepas_semua_wasd()
			return true
		var arah: Vector2 = (sasaran - pos).normalized()
		bot.bot_input_storage.tekan_wasd(bot.bot_input_storage.kunci_arah_lapan(arah))
		await bot.get_tree().physics_frame
	bot.bot_input_storage.lepas_semua_wasd()
	return bot._pemain != null and is_instance_valid(bot._pemain) and bot._pemain.global_position.distance_to(sasaran) <= julat + 4.0

func _sisi_semasa_betul(ke_angkasa: bool, info: Dictionary) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var pusat: Vector2 = info.get("pusat", Vector2.ZERO)
	var dalam: Vector2 = info.get("dalam", pusat)
	var luar: Vector2 = info.get("luar", pusat)
	var pos: Vector2 = bot._pemain.global_position
	# Jika nak keluar base, pemain patut lebih dekat ke sisi dalam.
	# Jika nak masuk base, pemain patut lebih dekat ke sisi luar.
	if ke_angkasa:
		return pos.distance_to(dalam) <= pos.distance_to(luar) + 8.0
	return pos.distance_to(luar) <= pos.distance_to(dalam) + 8.0

func _lalu_pintu_adaptif(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var label := "keluar base" if ke_angkasa else "masuk base"
	var info := _pilih_pintu(ke_angkasa)
	if not bool(info.get("ok", false)):
		bot._log("Pintu base %s: tiada pintu ditemui." % label)
		return false
	var pusat: Vector2 = info.get("pusat", Vector2.ZERO)
	var dalam: Vector2 = info.get("dalam", pusat)
	var luar: Vector2 = info.get("luar", pusat)
	var sisi_mula: Vector2 = dalam if ke_angkasa else luar
	var sisi_tengah: Vector2 = pusat + (luar - pusat).normalized() * 6.0 if ke_angkasa else pusat + (dalam - pusat).normalized() * 6.0
	var sisi_akhir: Vector2 = luar if ke_angkasa else dalam
	bot._log("Pintu base %s: pusat=(%.0f,%.0f) mula=(%.0f,%.0f) akhir=(%.0f,%.0f) pos=(%.0f,%.0f)" % [
		label, pusat.x, pusat.y, sisi_mula.x, sisi_mula.y, sisi_akhir.x, sisi_akhir.y,
		bot._pemain.global_position.x, bot._pemain.global_position.y])

	# 1) Pergi ke sisi mula pintu dulu (adaptif ikut grid).
	var ok_mula := await _jalan_ke_titik(sisi_mula, 10.0, 18.0, "pintu sisi mula %s" % label)
	if not ok_mula:
		# Cuba terus ke pusat pintu jika sisi mula gagal.
		ok_mula = await _jalan_ke_titik(pusat, 12.0, 10.0, "pintu pusat fallback %s" % label)
	bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame

	# 2) Lintas pintu: depan pintu -> sisi akhir. Gerak lurus, beri masa pintu auto buka.
	var ok_depan := await _jalan_lurus_ke(sisi_tengah, 8.0, 4.0, "pintu depan %s" % label)
	if not ok_depan:
		await bot._tunggu(0.2)
		ok_depan = await _jalan_lurus_ke(pusat, 10.0, 3.0, "pintu depan2 %s" % label)
	await bot._tunggu(0.25)
	var ok_akhir := await _jalan_lurus_ke(sisi_akhir, 10.0, 5.0, "pintu sisi akhir %s" % label)
	if not ok_akhir:
		await bot._tunggu(0.2)
		ok_akhir = await _jalan_lurus_ke(sisi_akhir, 14.0, 4.0, "pintu sisi akhir2 %s" % label)
	# Jika masih belum melintas, cuba jalan grid ke sisi akhir (adaptif).
	if not ok_akhir and bot._pemain != null and is_instance_valid(bot._pemain):
		await bot.bot_nav_storage.jalan_grid(sisi_akhir, 10.0, 8.0, "pintu sisi akhir grid %s" % label, false)

	bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	var sisi_betul := false
	if ke_angkasa:
		sisi_betul = not _dalam_base_raycast(pos_akhir)
	else:
		sisi_betul = _dalam_base_raycast(pos_akhir)
	# Fallback selaras state Doorway jika perlu (hanya bila state belum selaras).
	if bot._gate != null and is_instance_valid(bot._gate) and bool(bot._gate.get("player_in_range")) and (bot._di_base() == ke_angkasa):
		var pos_sebelum: Vector2 = bot._pemain.global_position
		var pusat_klik: Vector2 = bot._gate.global_position + Vector2(0.0, -8.0)
		await bot.bot_input_storage.klik_dunia(pusat_klik)
		await bot._tunggu(0.25)
		if bot._pemain != null and bot._pemain.global_position.distance_to(pos_sebelum) > 20.0:
			bot._log("Pintu base %s: state diselaraskan melalui Doorway." % label)
			pos_akhir = bot._pemain.global_position
			sisi_betul = (bot._di_base() != ke_angkasa)
	var berjaya: bool = (bot._di_base() != ke_angkasa) or sisi_betul
	bot._log("Pintu base %s: selesai pos=(%.0f, %.0f) state=%s base=%s sisi_betul=%s" % [
		label, pos_akhir.x, pos_akhir.y, bot._nama_state(), str(bot._di_base()), str(sisi_betul)])
	return berjaya

func pergi_dan_guna_gate(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	# Botbase: guna gate utama (modul gate lombong), bukan pintu adaptif.
	if bot.bot_gate != null and bot.bot_gate.adalah_botbase():
		await bot.bot_gate.pergi_dan_guna_gate(ke_angkasa)
		return bot._di_base() != ke_angkasa
	cari_gate()
	if not ke_angkasa and bot._di_base():
		bot._log("Bot sudah dalam base; tidak perlu masuk.")
		return true
	if ke_angkasa and not bot._di_base():
		bot._log("Bot sudah di luar base; tidak perlu keluar.")
		return true
	var label := "keluar base" if ke_angkasa else "masuk base"
	bot._log("Gate %s: mula (adaptif)" % label)
	var ok := await _lalu_pintu_adaptif(ke_angkasa)
	# Satu percubaan lagi jika gagal (kedudukan mungkin berubah).
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		if (ke_angkasa and bot._di_base()) or (not ke_angkasa and not bot._di_base()):
			bot._log("Gate %s: cuba sekali lagi." % label)
			ok = await _lalu_pintu_adaptif(ke_angkasa)
	bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	return ok or (bot._di_base() != ke_angkasa)
func titik_luar_pintu() -> Vector2:
	var info := _pilih_pintu(false)
	if bool(info.get("ok", false)):
		return info.get("luar", bot._pemain.global_position if bot._pemain != null else Vector2(141, 160))
	return bot._pemain.global_position if bot._pemain != null else Vector2(141, 160)

func titik_dalam_pintu() -> Vector2:
	var info := _pilih_pintu(true)
	if bool(info.get("ok", false)):
		return info.get("dalam", bot._pemain.global_position if bot._pemain != null else Vector2(141, 186))
	return bot._pemain.global_position if bot._pemain != null else Vector2(141, 186)
