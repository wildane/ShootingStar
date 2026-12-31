extends RefCounted

const ID_AIS := "item_0002"
const ID_SILIKA := "item_0003"
const ID_BESI := "item_0001"
const ITEM_SASARAN := [ID_AIS, ID_SILIKA, ID_BESI]
const JARAK_DEKAT_ASTEROID := 260.0
const JARAK_DEKAT_STORAGE := 72.0

var bot: Node
var _fasa := "idle"
var _storage_selesai: Dictionary = {}
var _cooldown_hingga := 0.0

func _init(b: Node) -> void:
	bot = b

func reset_fasa() -> void:
	_fasa = "idle"

func _bot_dalam_asteroid() -> bool:
	if bot == null or bot.bot_nav_storage == null:
		return false
	if bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	if not bot.bot_nav_storage.has_method("dalam_asteroid_fizik"):
		return false
	return bool(bot.bot_nav_storage.dalam_asteroid_fizik(bot._pemain.global_position))

func _bot_ada_item() -> bool:
	for id_item in ITEM_SASARAN:
		if _inventori_bot(id_item) > 0:
			return true
	return false

func _dekat_storage_semasa() -> bool:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return false
	var pos: Vector2 = bot._pemain.global_position
	for st in _cari_storage_asteroid():
		if pos.distance_to((st as Node2D).global_position) <= JARAK_DEKAT_STORAGE + 2.0:
			return true
	return false

func perlu_storage() -> bool:
	if Time.get_ticks_msec() / 1000.0 < _cooldown_hingga:
		return false
	# Tiada had minimum 100: mana-mana storage dekat asteroid sah dihantar
	# semua item bot, dan bot tanpa item pun tetap pergi ke storage.
	return not _cari_storage_asteroid().is_empty()

func tick() -> String:
	return await jalankan_state()

func jalankan_state() -> String:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	# Cari destinasi dahulu; jika tiada storage, log dan kekal diam tanpa gerak gate.
	var senarai := _cari_storage_asteroid()
	if senarai.is_empty():
		bot._log("Storage: tiada storage dekat asteroid.")
		if bot.bot_input_storage != null:
			bot.bot_input_storage.lepas_semua_wasd()
		return "tiada_storage"
	# Jika dalam base (state BaseState), keluar gate dahulu.
	# Jangan guna kotak kasar: titik angkasa dekat gate boleh masuk kotak tetapi
	# bot sebenarnya di luar base (state angkasa) dan tidak perlu keluar gate.
	if bot._di_base():
		var di_botbase: bool = bot.bot_gate != null and bot.bot_gate.has_method("_bot_di_botbase") and bool(bot.bot_gate.call("_bot_di_botbase"))
		if di_botbase:
			bot._log("Storage: keluar gate")
			var keluar: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
			if bot._di_base():
				bot._log("Storage: gagal keluar gate")
				return "gagal_keluar_gate"
			if not keluar:
				bot._log("Storage: gate lapor gagal tetapi state sudah angkasa; teruskan")
			bot.bot_input_storage.lepas_semua_wasd()
			await bot.get_tree().physics_frame
			if bot._pemain == null or not is_instance_valid(bot._pemain):
				return "gagal_jalan"
		else:
			# Bot dalam base pemain/asteroid (bukan botbase). Jangan paksa keluar;
			# storage sasaran mungkin dalam base sama atau perlu keluar ikut pintu base itu.
			bot._log("Storage: bot dalam base asteroid; cuba cari storage tanpa keluar botbase.")
	# Sudah di angkasa: pergi terus ke storage asteroid (laluan grid/collision).
	# Bot tanpa item yang sudah tiba di storage: duduk diam dalam modul ini.
	if not _bot_ada_item() and _dekat_storage_semasa():
		bot.bot_input_storage.lepas_semua_wasd()
		if _fasa != "diam":
			bot._log("Storage: bot tiada item; duduk diam di storage.")
		_fasa = "diam"
		return "diam"
	# Pilih storage asteroid terdekat tanpa had minimum item.
	var sasaran: Node2D = senarai[0]
	var pos: Vector2 = sasaran.global_position
	var nama := _nama_storage(sasaran)
	bot._log("Storage: pilih %s di (%.0f, %.0f)" % [nama, pos.x, pos.y])
	# Jika storage dalam base fizikal (termasuk base asteroid pemain) dan bot di luar, masuk dulu.
	# Jika bot dalam base asteroid tetapi storage di luar, keluar dulu.
	var s_dalam_fiz: bool = bot.bot_nav_storage != null and bot.bot_nav_storage.dalam_base_fizikal(pos)
	var bot_dalam_fiz: bool = (bot.bot_nav_storage != null and bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position)) or _bot_dalam_asteroid()
	if bot_dalam_fiz and not s_dalam_fiz and bot._di_base():
		var di_botbase2: bool = bot.bot_gate != null and bot.bot_gate.has_method("_bot_di_botbase") and bool(bot.bot_gate.call("_bot_di_botbase"))
		if not di_botbase2:
			bot._log("Storage: keluar base asteroid untuk capai %s" % nama)
			var keluar2: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(true)
			if bot._di_base():
				bot._log("Storage: gagal keluar base asteroid")
				return "gagal_keluar_gate"
			bot.bot_input_storage.lepas_semua_wasd()
			await bot.get_tree().physics_frame
			bot_dalam_fiz = bot.bot_nav_storage != null and bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position)
	if (not bot_dalam_fiz) and s_dalam_fiz and not bot._di_base():
		bot._log("Storage: masuk base asteroid untuk capai %s" % nama)
		var masuk0: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
		bot.bot_input_storage.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		if not bot._di_base() and not _bot_dalam_asteroid() and not (bot.bot_nav_storage != null and bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position)):
			bot._log("Storage: gagal masuk base asteroid untuk %s" % nama)
			return "gagal_jalan"
		bot_dalam_fiz = bot._di_base() or _bot_dalam_asteroid() or (bot.bot_nav_storage != null and bot.bot_nav_storage.dalam_base_fizikal(bot._pemain.global_position))
	var tiba: bool = await bot.bot_nav_storage.pergi_ke(pos, {"julat": JARAK_DEKAT_STORAGE, "maks": 18.0, "label": "storage %s" % nama})
	if not tiba:
		# Offset adaptif (bukan posisi tetap): cuba pelbagai arah/jarak sehingga jumpa laluan sah.
		for radius in [24.0, 48.0, 72.0]:
			var jumpa := false
			for i in 8:
				var sudut := float(i) * PI / 4.0
				var off: Vector2 = Vector2(cos(sudut), sin(sudut)) * radius
				var calon: Vector2 = pos + off
				if not bot.bot_nav_storage.boleh_capai(calon):
					continue
				tiba = await bot.bot_nav_storage.pergi_ke(calon, {"julat": 10.0, "maks": 10.0, "label": "storage %s offset" % nama})
				if tiba:
					jumpa = true
					break
			if jumpa:
				break
	if not tiba:
		bot._log("Storage: gagal sampai %s; cuba lain kali." % nama)
		_storage_selesai[_kunci_storage(sasaran)] = true
		return "gagal_jalan"
	bot.bot_input_storage.lepas_semua_wasd()
	await bot.get_tree().physics_frame
	if not is_instance_valid(sasaran) or sasaran.is_queued_for_deletion():
		return "storage_hilang"
	# Bot tiada item: tetap datang ke storage, kemudian diam tanpa storage_aksi.
	if not _bot_ada_item():
		bot.bot_input_storage.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		if _fasa != "diam":
			bot._log("Storage: tiba di %s tetapi tiada item; duduk diam." % nama)
		_fasa = "diam"
		return "diam"
	# Tunggu sebentar supaya state inventori/storage stabil.
	await bot._tunggu(0.3)
	_log_ringkas_storage(sasaran, "sebelum")
	var ada_perubahan := await _topup_storage(sasaran)
	await bot._tunggu(0.4)
	_log_ringkas_storage(sasaran, "selepas")
	if not ada_perubahan:
		# Tiada item boleh dipindah (inventori bot tak cukup) atau sudah cukup.
		_storage_selesai[_kunci_storage(sasaran)] = true
		_cooldown_hingga = Time.get_ticks_msec() / 1000.0 + 15.0
		bot._log("Storage: tiada perubahan pada %s; tandakan selesai." % nama)
	# Semak sama ada masih ada storage asteroid perlu top-up.
	if not bot._di_base() and not _bot_dalam_asteroid():
		bot._log("Storage: balik gate")
		var masuk: bool = await bot.bot_gate_storage.pergi_dan_guna_gate(false)
		if not masuk and not bot._di_base() and not _bot_dalam_asteroid():
			bot._log("Storage: gagal masuk gate")
			return "gagal_jalan"
	for s2 in _cari_storage_asteroid():
		if _storage_perlu_topup(s2):
			return "perlu_lagi"
	_storage_selesai.clear()
	bot._log("Storage: semua storage dekat asteroid selesai disemak.")
	return "siap"

func _nama_storage(s: Node2D) -> String:
	return "storage@%.0f,%.0f" % [s.global_position.x, s.global_position.y]

func _kunci_storage(s: Node2D) -> String:
	return "%d,%d" % [int(round(s.global_position.x)), int(round(s.global_position.y))]

func _cari_storage_asteroid() -> Array:
	var hasil: Array = []
	if bot == null or bot.get_tree() == null:
		return hasil
	var grup := bot.get_tree().get_nodes_in_group("Storage")
	var meteor_pos := _pos_meteorit()
	for s in grup:
		if not (s is Node2D) or not is_instance_valid(s) or s.is_queued_for_deletion():
			continue
		var n := s as Node2D
		# Hanya storage dekat asteroid (bukan storage dalam base utama/botbase).
		# Jangan guna dalam_base_fizikal sahaja: itu juga menapis storage di dalam base pemain di asteroid.
		var pos_s := n.global_position
		var dalam_base_utama: bool = pos_s.x >=  bot.KOTAK_BASE_MIN.x and pos_s.x <= bot.KOTAK_BASE_MAKS.x and pos_s.y >= bot.KOTAK_BASE_MIN.y and pos_s.y <= bot.KOTAK_BASE_MAKS.y
		if dalam_base_utama:
			continue
		if not _dekat_asteroid(n.global_position, meteor_pos):
			continue
		hasil.append(n)
	# Susun ikut jarak pemain supaya perjalanan masuk akal.
	if bot._pemain != null and is_instance_valid(bot._pemain):
		var asal: Vector2 = bot._pemain.global_position
		hasil.sort_custom(func(a, b): return asal.distance_to(a.global_position) < asal.distance_to(b.global_position))
	return hasil

func _pos_meteorit() -> Array:
	var out: Array = []
	if bot == null:
		return out
	var kamus: Dictionary = bot.kamus_meteorit()
	for k in kamus.keys():
		var m = kamus[k]
		if m is Node2D and is_instance_valid(m) and not m.is_queued_for_deletion():
			out.append((m as Node2D).global_position)
	return out

func _dekat_asteroid(pos: Vector2, meteor_pos: Array) -> bool:
	# Storage dikira dekat asteroid jika berdekatan kawasan spawn meteorit (pusat asteroid).
	if pos.distance_to(bot.KUNCI_AWAL) <= JARAK_DEKAT_ASTEROID:
		return true
	for p in meteor_pos:
		if pos.distance_to(p) <= JARAK_DEKAT_ASTEROID:
			return true
	return false


func _jumlah_dalam_storage(s: Node2D, id_item: String) -> int:
	if not s.has_method("bilangan_storan"):
		return _jumlah_dari_data(s, id_item)
	return int(s.call("bilangan_storan", id_item))

func _jumlah_dari_data(s: Node2D, id_item: String) -> int:
	var senarai = s.get("simpanan")
	if typeof(senarai) != TYPE_ARRAY:
		return 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _storage_perlu_topup(_s: Node2D) -> bool:
	# Tiada had 100: storage perlu diisi selagi bot masih ada item.
	return _bot_ada_item()

func _log_ringkas_storage(s: Node2D, label: String) -> void:
	var ais := _jumlah_dalam_storage(s, ID_AIS)
	var silika := _jumlah_dalam_storage(s, ID_SILIKA)
	var besi := _jumlah_dalam_storage(s, ID_BESI)
	bot._log("Storage %s %s: Ice=%d Silica=%d Iron=%d" % [_nama_storage(s), label, ais, silika, besi])

func _inventori_bot(id_item: String) -> int:
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func _hantar_storage_aksi(data: Dictionary) -> void:
	NetworkManager.send(data)

func _topup_storage(s: Node2D) -> bool:
	var berubah := false
	for id_item in ITEM_SASARAN:
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			return berubah
		var ada_bot := _inventori_bot(id_item)
		if ada_bot <= 0:
			bot._log("Storage %s: bot tiada %s, skip." % [_nama_storage(s), id_item])
			continue
		var ada_storage := _jumlah_dalam_storage(s, id_item)
		# Hantar semua item yang bot ada; tiada syarat bawah 100.
		var pindah := ada_bot
		bot._log("Storage %s: simpan %s sebanyak %d (storage=%d bot=%d)" % [
			_nama_storage(s), id_item, pindah, ada_storage, ada_bot])
		_hantar_storage_aksi({
			"type": "storage_aksi",
			"x": s.global_position.x,
			"y": s.global_position.y,
			"aksi": "simpan",
			"id": id_item,
			"jumlah": pindah,
		})
		# Tunggu server balas storage_state + inventori.
		await _tunggu_kemas_kini_storage(s, id_item, ada_storage, pindah)
		berubah = true
	return berubah

func _tunggu_kemas_kini_storage(s: Node2D, id_item: String, sebelum: int, pindah: int) -> void:
	var akhir := Time.get_ticks_msec() + 2500
	var sasaran_jangka := sebelum + pindah
	while Time.get_ticks_msec() < akhir:
		await bot.get_tree().physics_frame
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			return
		var kini := _jumlah_dalam_storage(s, id_item)
		if kini >= sasaran_jangka:
			return
		# Juga terima jika inventori bot sudah berkurang dan storage berubah sedikit.
		if kini != sebelum:
			# beri sedikit masa untuk mesej inventori ikut.
			await bot._tunggu(0.1)
			return
	await bot._tunggu(0.1)