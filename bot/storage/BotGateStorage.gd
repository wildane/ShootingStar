extends RefCounted

## Pengendali pintu modul storage. Semua pengiraan titik luar/tengah/dalam
## dibuat oleh BotNavStorage menggunakan paksi bukaan sebenar GridNavigasi
## asteroid dan data BuildGrid/group Pintu. Tiada koordinat tetap atau kotak
## buta; pintu dipindah/dibina semula akan dicari semula setiap kali.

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
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.dalam_base_fizikal(c)
	return bot._di_base()

func _calon_pintu() -> Array:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.calon_pintu_semua()
	return []

func _dua_sisi(pusat: Vector2) -> Dictionary:
	if bot.bot_nav_storage != null:
		return bot.bot_nav_storage.dua_sisi_pintu(pusat, bot.bot_nav_storage.sasaran_storage_dalam())
	return {"ok": false, "pusat": pusat, "dalam": pusat, "luar": pusat, "tengah": pusat, "normal": Vector2.UP}

func _pilih_pintu(ke_angkasa: bool) -> Dictionary:
	if bot.bot_nav_storage == null:
		return {"ok": false}
	var sasaran: Vector2 = bot.bot_nav_storage.sasaran_storage_dalam()
	var info: Dictionary = bot.bot_nav_storage.cari_pintu(sasaran, not ke_angkasa)
	return info

func _jalan_lurus_ke(sasaran: Vector2, julat: float = 6.0, maks_saat: float = 4.0, label: String = "") -> bool:
	# Kekalkan nama API lama, tetapi kini 4 arah satu paksi dan ikut tengah.
	if bot.bot_nav_storage == null:
		return false
	return await bot.bot_nav_storage.jalan_lurus_4arah(sasaran, julat, maks_saat, label)

func _lalu_pintu_adaptif(ke_angkasa: bool) -> bool:
	if bot.bot_nav_storage == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var sasaran: Vector2 = bot.bot_nav_storage.sasaran_storage_dalam()
	var ke_dalam: bool = not ke_angkasa
	var ok: bool = await bot.bot_nav_storage.lintas_pintu(sasaran, ke_dalam, 16.0)
	if not ok:
		return false
	var pos: Vector2 = bot._pemain.global_position
	return bot.bot_nav_storage.dalam_base_fizikal(pos) == ke_dalam

func pergi_dan_guna_gate(ke_angkasa: bool) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	# Botbase: guna gate utama (modul gate lombong), bukan pintu adaptif.
	var di_botbase: bool = false
	if bot.bot_gate != null and bot.bot_gate.has_method("_bot_di_botbase"):
		di_botbase = bool(bot.bot_gate.call("_bot_di_botbase"))
	elif bot.bot_gate != null and bot.bot_gate.has_method("adalah_botbase"):
		di_botbase = bool(bot.bot_gate.call("adalah_botbase"))
	if bot.bot_gate != null and di_botbase:
		await bot.bot_gate.pergi_dan_guna_gate(ke_angkasa)
		return bot._di_base() != ke_angkasa
	cari_gate()
	var nav = bot.bot_nav_storage
	if nav == null:
		return false
	var pos_mula: Vector2 = bot._pemain.global_position
	var di_dalam_fiz: bool = nav.dalam_base_fizikal(pos_mula)
	var label := "keluar base" if ke_angkasa else "masuk base"
	if ke_angkasa:
		if not di_dalam_fiz:
			bot._log("Gate %s: bot sudah di luar base fizikal." % label)
			return true
	else:
		if di_dalam_fiz:
			bot._log("Gate %s: bot sudah dalam base fizikal." % label)
			return true
	bot._log("Gate %s: mula (fasa pintu 4 arah)." % label)
	var sasaran: Vector2 = Vector2.INF
	if not ke_angkasa:
		sasaran = nav.sasaran_storage_dalam()
	var ok: bool = await nav.lintas_pintu(sasaran, not ke_angkasa, 16.0)
	if not ok and bot._pemain != null and is_instance_valid(bot._pemain):
		# Satu percubaan lagi jika kedudukan/pintu berubah.
		bot._log("Gate %s: cuba sekali lagi." % label)
		ok = await nav.lintas_pintu(sasaran, not ke_angkasa, 12.0)
	bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	var pos_akhir: Vector2 = bot._pemain.global_position if bot._pemain != null else pos_mula
	var di_dalam_akhir: bool = nav.dalam_base_fizikal(pos_akhir)
	bot._log("Gate %s: selesai pos=(%.0f, %.0f) dalam_base=%s" % [
		label, pos_akhir.x, pos_akhir.y, str(di_dalam_akhir)])
	if ke_angkasa:
		return not di_dalam_akhir
	return di_dalam_akhir

func titik_luar_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_luar_pintu(bot.bot_nav_storage.sasaran_storage_dalam())

func titik_dalam_pintu() -> Vector2:
	if bot.bot_nav_storage == null:
		return bot._pemain.global_position if bot._pemain != null else Vector2.ZERO
	return bot.bot_nav_storage.titik_dalam_pintu(bot.bot_nav_storage.sasaran_storage_dalam())
