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

func _dalam_base_titik(c: Vector2) -> bool:
	var nav = bot.bot_nav_storage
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

func _pergi_ke_storage(s: Node2D) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	return await _pastikan_sisi(s.global_position, "Hunger")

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
	var k: Node2D = _cari_kitchen_terdekat()
	if k == null:
		bot._log("Hunger: tiada kitchen dijumpai.")
		return "tiada_kitchen"
	if not await _pergi_ke_storage(s):
		return "gagal_keluar_gate"
	var tiba: bool = await bot.bot_nav_storage.pergi_ke(s.global_position, {"julat": 72.0, "maks": 20.0, "label": "storage hunger"})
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
	k = _cari_kitchen_terdekat()
	if k == null:
		bot._log("Hunger: tiada kitchen dijumpai.")
		return "tiada_kitchen"
	var titik: Vector2 = k.global_position + Vector2(0.0, 18.0)
	await _pastikan_sisi(k.global_position, "Hunger")
	var tiba2: bool = await bot.bot_nav_storage.pergi_ke(titik, {"julat": 10.0, "maks": 20.0, "label": "kitchen"})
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