extends RefCounted

var bot: Node
var _masa_cas_gagal := 0

func _init(b: Node) -> void:
	bot = b

func jalankan_state() -> String:
	var e := tenaga()
	if e <= 0.0:
		await urus_tenaga(true)
		return "tenaga_pulih_30"
	if e <= bot.TENAGA_KE_CHARGER:
		await urus_tenaga(false)
		return "cas_selesai"
	return "tenaga_cukup"

func _dalam_base_titik(c: Vector2) -> bool:
	var nav = bot.get("bot_nav_storage")
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_base_fizikal"):
		return bool(nav.dalam_base_fizikal(c))
	if bot.has_method("_di_base") and bot._pemain != null and is_instance_valid(bot._pemain) \
			and bot._pemain.global_position.distance_to(c) <= 0.5:
		return bool(bot._di_base())
	return false

func _pastikan_sisi(tujuan: Vector2, label: String) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var gate = bot.get("bot_gate_storage")
	if gate == null or not is_instance_valid(gate):
		return true
	if gate.has_method("pastikan_sisi"):
		return bool(await gate.pastikan_sisi(tujuan, label))
	if not gate.has_method("pergi_dan_guna_gate"):
		return true
	var pos: Vector2 = bot._pemain.global_position
	var bot_dalam := _dalam_base_titik(pos)
	var tujuan_dalam := _dalam_base_titik(tujuan)
	if bot_dalam == tujuan_dalam:
		return true
	if bot_dalam:
		bot._log("%s: keluar gate (base)" % label)
		return bool(await gate.pergi_dan_guna_gate(true))
	bot._log("%s: masuk gate (base)" % label)
	return bool(await gate.pergi_dan_guna_gate(false))

func tenaga() -> float:
	if bool(bot.get("mod_npc")) and bot.get("npc_host") != null:
		return float(bot.npc_host.npc_tenaga())
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and v.has("tenaga"):
		return float(v["tenaga"])
	return bot.TENAGA_PENUH

func tenaga_maks() -> float:
	if bool(bot.get("mod_npc")) and bot.get("npc_host") != null:
		return float(bot.npc_host.npc_tenaga_maks())
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and v.has("max_energy"):
		return float(v["max_energy"])
	return bot.TENAGA_PENUH

func cari_stesen_cas() -> Node2D:
	if bot._level == null or not is_instance_valid(bot._level):
		return null
	var senarai := bot.get_tree().get_nodes_in_group(bot.NAMA_KUMPULAN_CAS)
	for n in senarai:
		if n is Node2D and is_instance_valid(n):
			return n as Node2D
	var nod: Node = bot._level.find_child(bot.NAMA_NOD_CAS, true, false)
	if nod is Node2D and is_instance_valid(nod):
		return nod as Node2D
	return null

func tunggu_tenaga_pulih(sasaran: float, sebab: String) -> void:
	bot.bot_input_energi.lepas_semua_wasd()
	bot._log("Tenaga %.0f/%.0f: %s. Tunggu diam (tanpa WASD) sampai %.0f." % [
		tenaga(), tenaga_maks(), sebab, sasaran])
	while (bool(bot.get("mod_npc")) or NetworkManager.socket != null) and tenaga() < sasaran:
		bot.bot_input_energi.lepas_semua_wasd()
		await bot._tunggu(0.5)
	bot.bot_input_energi.lepas_semua_wasd()
	bot._log("Tenaga pulih: %.0f/%.0f" % [tenaga(), tenaga_maks()])

func cas_di_stesen(sasaran: float, sebab: String) -> void:
	if Time.get_ticks_msec() - _masa_cas_gagal < 20000:
		bot._log("Cas baru-baru ini gagal; tunggu %ds sebelum cuba lagi." % int((20000 - (Time.get_ticks_msec() - _masa_cas_gagal)) / 1000.0))
		await bot._tunggu(2.0)
		return
	var stesen := cari_stesen_cas()
	if stesen == null:
		bot._log("Stesen cas tidak dijumpai (%s/%s): %s. Kekal diam." % [bot.NAMA_KUMPULAN_CAS, bot.NAMA_NOD_CAS, sebab])
		bot.bot_input_energi.lepas_semua_wasd()
		return
	var pos := stesen.global_position
	await _pastikan_sisi(pos, "Energi")
	var sasaran_jalan := pos
	if bot._pemain != null:
		var jarak_bot: float = bot._pemain.global_position.distance_to(pos)
		if jarak_bot > bot.JARAK_CAS:
			var arah: Vector2 = (bot._pemain.global_position - pos)
			if arah.length() < 0.01:
				arah = Vector2.UP
			arah = arah.normalized()
			sasaran_jalan = pos + arah * (bot.JARAK_CAS - 4.0)
	bot._log("Tenaga %.0f/%.0f: %s. Pergi ke stesen cas (%.0f, %.0f) sampai %.0f." % [
		tenaga(), tenaga_maks(), sebab, pos.x, pos.y, sasaran])
	var gagal_jalan := 0
	if bot._pemain != null and bot._pemain.global_position.distance_to(pos) > bot.JARAK_CAS:
		var tiba: bool = await bot.bot_nav_energi.pergi_ke(sasaran_jalan, {"julat": 4.0, "maks": 20.0, "label": "stesen cas"})
		if not tiba:
			gagal_jalan += 1
			bot._log("Belum sampai stesen cas (jarak %.0f); cuba tunggu di sini (%d)." % [
				bot._pemain.global_position.distance_to(pos) if bot._pemain != null else -1.0, gagal_jalan])
	bot.bot_input_energi.lepas_semua_wasd()
	var gelung_tunggu := 0
	while (bool(bot.get("mod_npc")) or NetworkManager.socket != null) and tenaga() < sasaran:
		bot.bot_input_energi.lepas_semua_wasd()
		if bot._pemain != null and stesen != null and is_instance_valid(stesen):
			var jarak: float = bot._pemain.global_position.distance_to(stesen.global_position)
			if jarak > bot.JARAK_CAS + 6.0:
				gelung_tunggu += 1
				bot._log("Belum dalam radius cas (jarak %.0f); cuba jalan semula (%d)." % [jarak, gelung_tunggu])
				await _pastikan_sisi(pos, "Energi")
				var tiba2: bool = await bot.bot_nav_energi.pergi_ke(sasaran_jalan, {"julat": 4.0, "maks": 8.0, "label": "stesen cas"})
				bot.bot_input_energi.lepas_semua_wasd()
				if not tiba2:
					gagal_jalan += 1
				if gagal_jalan >= 3:
					bot._log("Tak boleh sampai stesen cas selepas %d cubaan; berhenti tunggu/teruskan kitaran." % gagal_jalan)
					_masa_cas_gagal = Time.get_ticks_msec()
					break
		await bot._tunggu(0.5)
	bot.bot_input_energi.lepas_semua_wasd()
	bot._log("Status cas: tenaga %.0f/%.0f (sasaran %.0f)." % [tenaga(), tenaga_maks(), sasaran])

func urus_tenaga(selepas_kosong: bool = false) -> bool:
	var e := tenaga()
	if e <= 0.0 or selepas_kosong:
		await tunggu_tenaga_pulih(bot.TENAGA_PULIH_MIN, "tenaga kosong")
		await cas_di_stesen(bot.TENAGA_PENUH, "sudah 30; cas sampai penuh")
		return true
	if e <= bot.TENAGA_KE_CHARGER:
		await cas_di_stesen(bot.TENAGA_PENUH, "tenaga <= 50; perlu cas sampai 100")
		return true
	return true
func reset_fasa() -> void:
	pass

func tick() -> String:
	return await jalankan_state()
