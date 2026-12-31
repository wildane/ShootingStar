extends RefCounted

## Modul bot: hunger. Bila bot lapar, pergi Storage, check fish fillet.
## Kalau ada, ambil dan pergi kitchen untuk masak. Kalau tak ada, buat
## apa-apa (return tiada_fillet).

const StatusPemainScript := preload("res://scene/astro/StatusPemain.gd")

var bot: Node
var _fasa := "idle"

func _init(b: Node) -> void:
	bot = b

func reset_fasa() -> void:
	_fasa = "idle"

func _hunger_bot() -> float:
	var v = NetworkManager.vital_tersimpan
	if typeof(v) == TYPE_DICTIONARY and v.has("hunger"):
		return float(v["hunger"])
	return 100.0

func perlu_hunger() -> bool:
	return _hunger_bot() <= 30.0

func _kira_inventori(id_item: String) -> int:
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _cari_storage_fillet() -> Node2D:
	var kandidat: Array = []
	if bot.get_tree() == null:
		return null
	for s in bot.get_tree().get_nodes_in_group("Storage"):
		if not (s is Node2D) or not is_instance_valid(s) or s.is_queued_for_deletion():
			continue
		var bil := 0
		if s.has_method("bilangan_storan"):
			bil = int(s.call("bilangan_storan", "item_0005"))
		else:
			var sim = s.get("simpanan")
			if typeof(sim) == TYPE_ARRAY:
				for e in sim:
					if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0005":
						bil += int(e.get("kuantiti", 0))
		if bil > 0:
			kandidat.append(s)
	if kandidat.is_empty():
		return null
	if bot._pemain != null and is_instance_valid(bot._pemain):
		var pos: Vector2 = bot._pemain.global_position
		kandidat.sort_custom(func(a, b): return pos.distance_to(a.global_position) < pos.distance_to(b.global_position))
	return kandidat[0] as Node2D

func _pergi_ke_storage(s: Node2D) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var bot_dalam_base: bool = bot._di_base() or bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position)
	# Storage dianggap "dalam base" jika dalam kotak base utama ATAU tertutup dinding base (raycast).
	var s_dalam_base: bool = bot.bot_nav_storage.dalam_base_fizikal(s.global_position)
	if not s_dalam_base:
		s_dalam_base = s.global_position.x >= bot.KOTAK_BASE_MIN.x and s.global_position.x <= bot.KOTAK_BASE_MAKS.x and s.global_position.y >= bot.KOTAK_BASE_MIN.y and s.global_position.y <= bot.KOTAK_BASE_MAKS.y
	if bot_dalam_base and not s_dalam_base:
		bot._log("Hunger: keluar gate (base)")
		await bot.bot_gate_storage.pergi_dan_guna_gate(true)
		if bot._di_base() or bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position):
			return false
	elif (not bot_dalam_base) and s_dalam_base:
		bot._log("Hunger: masuk gate (base)")
		await bot.bot_gate_storage.pergi_dan_guna_gate(false)
		if not (bot._di_base() or bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position)):
			return false
	return true

func _cari_kitchen_terdekat() -> Node2D:
	var kandidat: Array = []
	if bot.get_tree() == null:
		return null
	for k in bot.get_tree().get_nodes_in_group("Kitchen"):
		if k is Node2D and is_instance_valid(k) and not k.is_queued_for_deletion():
			kandidat.append(k)
	if kandidat.is_empty():
		return null
	if bot._pemain != null and is_instance_valid(bot._pemain):
		var pos: Vector2 = bot._pemain.global_position
		kandidat.sort_custom(func(a, b): return pos.distance_to(a.global_position) < pos.distance_to(b.global_position))
	return kandidat[0] as Node2D

func tick() -> String:
	return await jalankan()

func jalankan() -> String:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	if not perlu_hunger():
		return "siap"
	# Kalau dah ada makanan siap, tak perlu masak.
	if _kira_inventori("item_0034") > 0 or _kira_inventori("item_0035") > 0 or _kira_inventori("item_0012") > 0:
		return "siap"
	var s: Node2D = _cari_storage_fillet()
	if s == null:
		bot._log("Hunger: tiada fish fillet dalam Storage.")
		return "tiada_fillet"
	if not await _pergi_ke_storage(s):
		return "gagal_keluar_gate"
	var tiba: bool = await bot.bot_nav_storage.jalan_grid(s.global_position, 72.0, 20.0, "storage hunger", false)
	if not tiba:
		tiba = await bot.bot_nav_storage.jalan_ke(s.global_position, 72.0, 8.0, "storage hunger")
	if not tiba:
		return "gagal_jalan"
	bot.bot_input_storage.lepas_semua_wasd()
	await bot._tunggu(0.3)
	if not is_instance_valid(s) or s.is_queued_for_deletion():
		return "storage_hilang"
	# Ambil 1 fish fillet.
	NetworkManager.send({
		"type": "storage_aksi",
		"x": s.global_position.x,
		"y": s.global_position.y,
		"aksi": "ambil",
		"id": "item_0005",
		"jumlah": 1,
	})
	var akhir := Time.get_ticks_msec() + 2500
	var sebelum := _kira_inventori("item_0005")
	while Time.get_ticks_msec() < akhir:
		await bot.get_tree().physics_frame
		if _kira_inventori("item_0005") != sebelum:
			break
	await bot._tunggu(0.2)
	if _kira_inventori("item_0005") <= 0:
		bot._log("Hunger: gagal ambil fish fillet.")
		return "gagal_ambil"
	# Pergi kitchen untuk masak.
	var k: Node2D = _cari_kitchen_terdekat()
	if k == null:
		bot._log("Hunger: tiada kitchen dijumpai.")
		return "tiada_kitchen"
	# Kitchen biasanya dalam base; kalau bot di luar, masuk base.
	if not bot._di_base() and bot.bot_nav_storage.dalam_base_fizikal(k.global_position):
		var masuk: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
		if not bot._di_base():
			return "gagal_masuk_gate"
	var titik: Vector2 = k.global_position + Vector2(0.0, 18.0)
	var tiba2: bool = await bot.bot_nav_storage.jalan_grid(titik, 10.0, 20.0, "kitchen", false)
	if not tiba2:
		tiba2 = await bot.bot_nav_storage.jalan_ke(titik, 10.0, 8.0, "kitchen")
	if not tiba2:
		return "gagal_jalan"
	bot.bot_input_storage.lepas_semua_wasd()
	await bot._tunggu(0.3)
	# Resipi Cooked Fish = indeks 4.
	const RESIPI_COOKED := 4
	NetworkManager.send({
		"type": "kitchen_aksi",
		"x": k.global_position.x,
		"y": k.global_position.y,
		"aksi": "pilih_resipi",
		"resipi": RESIPI_COOKED,
		"kuantiti": 1,
	})
	await bot.get_tree().physics_frame
	NetworkManager.send({
		"type": "kitchen_aksi",
		"x": k.global_position.x,
		"y": k.global_position.y,
		"aksi": "craft",
		"resipi": RESIPI_COOKED,
		"kuantiti": 1,
	})
	bot._log("Hunger: masak Cooked Fish dihantar.")
	# Tunggu masak siap (anggaran 8s).
	await bot._tunggu(8.0)
	# Ambil hasil masak.
	NetworkManager.send({
		"type": "kitchen_aksi",
		"x": k.global_position.x,
		"y": k.global_position.y,
		"aksi": "ambil",
		"id": "item_0034",
	})
	await bot._tunggu(0.5)
	return "siap"