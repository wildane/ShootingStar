extends RefCounted

const ID_AIS := "item_0002"
const ID_SILIKA := "item_0003"
const ID_BESI := "item_0001"
const SASARAN := 100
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

func perlu_storage() -> bool:
	if Time.get_ticks_msec() / 1000.0 < _cooldown_hingga:
		return false
	for st in _cari_storage_asteroid():
		if not _storage_perlu_topup(st):
			continue
		for id_item in ITEM_SASARAN:
			if _jumlah_dalam_storage(st, id_item) < SASARAN and _inventori_bot(id_item) > 0:
				return true
	return false

func tick() -> String:
	return await jalankan_state()

func jalankan_state() -> String:
	if bot == null or bot._pemain == null or not is_instance_valid(bot._pemain):
		return "tiada_pemain"
	# Jika dalam base (state atau kedudukan fizikal), keluar gate dahulu.
	var dalam_base_semasa: bool = bot._di_base() or _dalam_kotak_base(bot._pemain.global_position)
	if dalam_base_semasa:
		bot._log("Storage: keluar gate")
		await bot.bot_gate_storage.pergi_dan_guna_gate(true)
		if bot._di_base() or _dalam_kotak_base(bot._pemain.global_position):
			bot._log("Storage: gagal keluar gate")
			return "gagal_jalan"
	# Laluan adaptif: sentiasa pergi ke pintu base dahulu sebelum ke storage.
	# Kira titik luar pintu secara runtime (bukan posisi tetap), lalu guna grid/collision.
	var pintu_luar: Vector2 = bot.bot_gate_storage.titik_luar_pintu()
	if bot._pemain.global_position.distance_to(pintu_luar) > 18.0:
		bot._log("Storage: pergi ke pintu base dahulu (%.0f, %.0f)" % [pintu_luar.x, pintu_luar.y])
		var ok_pintu: bool = await bot.bot_nav_storage.jalan_grid(pintu_luar, 12.0, 18.0, "storage ke pintu base", false)
		if not ok_pintu:
			ok_pintu = await bot.bot_nav_storage.jalan_ke(pintu_luar, 12.0, 8.0, "storage ke pintu base")
		if not ok_pintu:
			ok_pintu = await bot.bot_gate_storage._jalan_lurus_ke(pintu_luar, 10.0, 6.0, "storage ke pintu base lurus")
		bot.bot_input_storage.lepas_semua_wasd()
		await bot.get_tree().physics_frame
		if bot._pemain == null or not is_instance_valid(bot._pemain):
			return "gagal_jalan"
	var senarai := _cari_storage_asteroid()
	if senarai.is_empty():
		bot._log("Storage: tiada storage dekat asteroid.")
		return "tiada_storage"
	# Pilih storage asteroid yang masih perlu top-up.
	var sasaran: Node2D = null
	for s in senarai:
		if not _storage_perlu_topup(s):
			continue
		sasaran = s
		break
	if sasaran == null:
		bot._log("Storage: semua storage dekat asteroid sudah cukup (>= %d)." % SASARAN)
		_storage_selesai.clear()
		return "cukup"
	var pos: Vector2 = sasaran.global_position
	var nama := _nama_storage(sasaran)
	bot._log("Storage: pilih %s di (%.0f, %.0f)" % [nama, pos.x, pos.y])
	var tiba: bool = await bot.bot_nav_storage.jalan_grid(pos, JARAK_DEKAT_STORAGE, 18.0, "storage %s" % nama, false)
	if not tiba:
		tiba = await bot.bot_nav_storage.jalan_ke(pos, JARAK_DEKAT_STORAGE, 8.0, "storage %s" % nama)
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
				tiba = await bot.bot_nav_storage.jalan_grid(calon, 10.0, 10.0, "storage %s offset" % nama, false)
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
	if not bot._di_base():
		bot._log("Storage: balik gate")
		await bot.bot_gate_storage.pergi_dan_guna_gate(false)
	for s2 in _cari_storage_asteroid():
		if _storage_perlu_topup(s2):
			return "perlu_lagi"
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
		# Jangan usik storage dalam kawasan base.
		if _dalam_kotak_base(n.global_position):
			continue
		# Hanya storage dekat asteroid.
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

func _dalam_kotak_base(c: Vector2) -> bool:
	return c.x >= bot.KOTAK_BASE_MIN.x and c.x <= bot.KOTAK_BASE_MAKS.x and c.y >= bot.KOTAK_BASE_MIN.y and c.y <= bot.KOTAK_BASE_MAKS.y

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

func _storage_perlu_topup(s: Node2D) -> bool:
	for id_item in ITEM_SASARAN:
		if _jumlah_dalam_storage(s, id_item) < SASARAN:
			return true
	return false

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

func _topup_storage(s: Node2D) -> bool:
	var berubah := false
	for id_item in ITEM_SASARAN:
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			return berubah
		var ada_storage := _jumlah_dalam_storage(s, id_item)
		if ada_storage >= SASARAN:
			continue
		var perlu := SASARAN - ada_storage
		var ada_bot := _inventori_bot(id_item)
		if ada_bot <= 0:
			bot._log("Storage %s: bot tiada %s, skip." % [_nama_storage(s), id_item])
			continue
		var pindah := mini(perlu, ada_bot)
		if pindah <= 0:
			continue
		bot._log("Storage %s: simpan %s sebanyak %d (storage=%d bot=%d sasaran=%d)" % [_nama_storage(s), id_item, pindah, ada_storage, ada_bot, SASARAN])
		NetworkManager.send({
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
	var sasaran_jangka := mini(SASARAN, sebelum + pindah)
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