extends RefCounted

## Modul bot: overweight. Bila bot overweight (berat > had pemain),
## cari Storage terdekat dan simpan semua lebihan barang ke situ
## (guna storage_aksi simpan yang sedia ada).

const StatusPemainScript := preload("res://scene/astro/StatusPemain.gd")

var bot: Node
var _fasa := "idle"

func _init(b: Node) -> void:
	bot = b

func reset_fasa() -> void:
	_fasa = "idle"

func _berat_bot() -> float:
	var senarai = NetworkManager.inventori_tersimpan
	return StatusPemainScript.berat_senarai(senarai)

func perlu_overweight() -> bool:
	return _berat_bot() > StatusPemainScript.HAD_BERAT_PEMAIN

func _cari_storage_terdekat() -> Node2D:
	var hasil: Array = []
	if bot.get_tree() == null:
		return null
	for s in bot.get_tree().get_nodes_in_group("Storage"):
		if s is Node2D and is_instance_valid(s) and not s.is_queued_for_deletion():
			hasil.append(s)
	if hasil.is_empty():
		return null
	if bot._pemain != null and is_instance_valid(bot._pemain):
		var pos: Vector2 = bot._pemain.global_position
		hasil.sort_custom(func(a, b): return pos.distance_to(a.global_position) < pos.distance_to(b.global_position))
	return hasil[0] as Node2D

func _pergi_ke_storage(s: Node2D) -> bool:
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if bot._di_base() and not bot.bot_nav_storage.dalam_base_fizikal(s.global_position):
		var keluar: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
		if bot._di_base():
			return false
		if not keluar and bot._di_base():
			return false
	elif (not bot._di_base()) and bot.bot_nav_storage.dalam_base_fizikal(s.global_position):
		var masuk: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
		if not bot._di_base():
			return false
		if not masuk and not bot._di_base():
			return false
	return true

func tick() -> String:
	return await jalankan()

func jalankan() -> String:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	if not perlu_overweight():
		return "siap"
	var s: Node2D = _cari_storage_terdekat()
	if s == null:
		bot._log("Overweight: tiada Storage dijumpai.")
		return "tiada_storage"
	if not await _pergi_ke_storage(s):
		return "gagal_keluar_gate"
	var tiba: bool = await bot.bot_nav_storage.jalan_grid(s.global_position, 72.0, 20.0, "storage overweight", false)
	if not tiba:
		tiba = await bot.bot_nav_storage.jalan_ke(s.global_position, 72.0, 8.0, "storage overweight")
	if not tiba:
		bot._log("Overweight: gagal sampai storage.")
		return "gagal_jalan"
	bot.bot_input_storage.lepas_semua_wasd()
	await bot._tunggu(0.3)
	if not is_instance_valid(s) or s.is_queued_for_deletion():
		return "storage_hilang"
	var berubah := false
	var pusing := 0
	while _berat_bot() > StatusPemainScript.HAD_BERAT_PEMAIN and pusing < 20:
		pusing += 1
		var inv = NetworkManager.inventori_tersimpan
		var pilih_id := ""
		var pilih_w := 0.0
		for e in inv:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var id := str(e.get("id", ""))
			var q := int(e.get("kuantiti", 0))
			if q <= 0:
				continue
			var w := StatusPemainScript.berat_item(id)
			if w <= 0.0:
				continue
			if w > pilih_w:
				pilih_w = w
				pilih_id = id
		if pilih_id == "":
			bot._log("Overweight: tiada item berat untuk disimpan.")
			break
		var excess: float = _berat_bot() - StatusPemainScript.HAD_BERAT_PEMAIN
		var store_qty: int = maxi(1, int(ceil(excess / pilih_w)))
		for e in inv:
			if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == pilih_id:
				store_qty = mini(store_qty, int(e.get("kuantiti", 0)))
		if store_qty <= 0:
			break
		bot._log("Overweight: simpan %s x%d ke storage" % [pilih_id, store_qty])
		NetworkManager.send({
			"type": "storage_aksi",
			"x": s.global_position.x,
			"y": s.global_position.y,
			"aksi": "simpan",
			"id": pilih_id,
			"jumlah": store_qty,
		})
		var sebelum: float = _berat_bot()
		var akhir := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < akhir:
			await bot.get_tree().physics_frame
			if _berat_bot() != sebelum:
				break
		await bot._tunggu(0.2)
		if _berat_bot() >= sebelum:
			bot._log("Overweight: tiada perubahan berat; berhenti.")
			break
		berubah = true
	# Balik ke base jika storage di asteroid.
	if not bot._di_base() and not bot.bot_nav_storage.dalam_base_fizikal(s.global_position):
		await bot.bot_gate_storage.pergi_dan_guna_gate(false)
	return "siap" if berubah else "perlu_lagi"