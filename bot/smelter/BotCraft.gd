extends RefCounted

var bot: Node

func _init(b: Node) -> void:
	bot = b

func jalankan_state() -> String:
	sahkan_craft_siap()
	var output := kira_output_steel()
	var need: int = int(bot.SASARAN_STEEL) - output
	if need <= 0:
		bot._log("Output Steel %d/%d; cukup, tak perlu craft." % [output, bot.SASARAN_STEEL])
		return "cukup"
	cari_smelter()
	if bot._smelter == null:
		bot._log("Craft: tiada SmelterNeutral sah; kekal posisi.")
		return "tiada_smelter"
	var besi := kira_inventori(bot.ID_BESI)
	var ais := kira_inventori(bot.ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(bot.BESI_PER_STEEL))), int(floor(float(ais) / float(bot.AIS_PER_STEEL))))
	if boleh <= 0:
		bot._log("Bahan tak cukup untuk craft Steel (besi=%d ais=%d)." % [besi, ais])
		return "bahan_tak_cukup"
	return await craft_steel_di_base()

func _pos_bot() -> Vector2:
	if bot == null:
		return Vector2.ZERO
	var p = bot.get("_pemain")
	if p != null and p is Node2D and is_instance_valid(p):
		return (p as Node2D).global_position
	return Vector2.ZERO

func _titik_smelter(s: Node2D) -> Vector2:
	return s.global_position + Vector2(0.0, 18.0)

func _smelter_neutral_sah(n) -> bool:
	if n == null or not is_instance_valid(n) or not (n is Node2D):
		return false
	if (n as Node).is_queued_for_deletion():
		return false
	if not n.is_in_group("PerabotNeutral") or n.is_in_group("Furniture"):
		return false
	if "nama_stesen" in n and str(n.get("nama_stesen")) != "Smelter":
		return false
	return true

func _senarai_smelter_neutral() -> Array:
	var hasil: Array = []
	if bot == null or not is_instance_valid(bot):
		return hasil
	var tree: SceneTree = null
	if bot.is_inside_tree():
		tree = bot.get_tree()
	elif bot._level != null and is_instance_valid(bot._level) and bot._level.is_inside_tree():
		tree = bot._level.get_tree()
	if tree != null:
		for kumpulan in ["PerabotNeutral", "Relau"]:
			for n in tree.get_nodes_in_group(kumpulan):
				if not hasil.has(n) and _smelter_neutral_sah(n):
					hasil.append(n)
	if bot._level != null and is_instance_valid(bot._level):
		var lama = bot._level.get_node_or_null("Y_Sort_Container/SmelterNeutral")
		if lama != null and not hasil.has(lama) and _smelter_neutral_sah(lama):
			hasil.append(lama)
	return hasil

func _dalam_asteroid(pos: Vector2) -> bool:
	if bot == null:
		return false
	var nav = bot.get("bot_nav_storage")
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_asteroid_fizik"):
		return bool(nav.dalam_asteroid_fizik(pos))
	return false

func _dalam_base_fizik(pos: Vector2) -> bool:
	if bot == null:
		return false
	var nav = bot.get("bot_nav_storage")
	if nav != null and is_instance_valid(nav) and nav.has_method("dalam_base_fizikal"):
		return bool(nav.dalam_base_fizikal(pos))
	if bot.has_method("_di_base") and _pos_bot().distance_to(pos) <= 0.5:
		return bool(bot._di_base())
	return false

func _boleh_capai_smelter(titik: Vector2) -> bool:
	if bot == null:
		return false
	var nav_st = bot.get("bot_nav_storage")
	if nav_st != null and is_instance_valid(nav_st) and nav_st.has_method("ada_grid") and bool(nav_st.ada_grid()):
		if _dalam_asteroid(titik) or _dalam_asteroid(_pos_bot()):
			if nav_st.has_method("boleh_capai"):
				return bool(nav_st.boleh_capai(titik))
	var nav = bot.get("bot_nav_smelter")
	if nav != null and is_instance_valid(nav) and nav.has_method("boleh_capai"):
		if bot.has_method("_di_base") and not bool(bot._di_base()) and _dalam_base_fizik(titik):
			return true
		return bool(nav.boleh_capai(titik))
	return true

func cari_smelter() -> void:
	if bot == null:
		return
	bot._smelter = null
	var senarai := _senarai_smelter_neutral()
	if senarai.is_empty():
		bot._log("Craft: tiada SmelterNeutral dalam dunia.")
		return
	var asal := _pos_bot()
	senarai.sort_custom(func(a, b) -> bool:
		var da: float = asal.distance_to((a as Node2D).global_position)
		var db: float = asal.distance_to((b as Node2D).global_position)
		if is_equal_approx(da, db):
			return (a as Node).get_instance_id() < (b as Node).get_instance_id()
		return da < db
	)
	for s in senarai:
		var nod := s as Node2D
		var titik := _titik_smelter(nod)
		if not _boleh_capai_smelter(titik):
			bot._log("Craft: SmelterNeutral di (%.0f, %.0f) tak boleh dicapai; cuba calon lain." % [nod.global_position.x, nod.global_position.y])
			continue
		bot._smelter = nod
		bot._log("Craft: SmelterNeutral dipilih di (%.0f, %.0f) (jarak %.0f, %d calon)" % [
			nod.global_position.x, nod.global_position.y, asal.distance_to(nod.global_position), senarai.size()])
		return
	bot._log("Craft: %d SmelterNeutral dijumpai tetapi tiada yang boleh dicapai; kekal posisi." % senarai.size())

func _mod_nav_ikut_posisi(titik: Vector2) -> String:
	if _dalam_base_fizik(_pos_bot()) and _dalam_base_fizik(titik):
		return "fizik"
	return "storage"

func _pastikan_sisi_base(titik: Vector2) -> void:
	if bot == null:
		return
	var gate = bot.get("bot_gate_storage")
	if gate == null or not is_instance_valid(gate):
		return
	if gate.has_method("pastikan_sisi"):
		await gate.pastikan_sisi(titik, "Craft")
		return
	if not gate.has_method("pergi_dan_guna_gate"):
		return
	var bot_dalam := _dalam_base_fizik(_pos_bot())
	var s_dalam := _dalam_base_fizik(titik)
	if bot_dalam == s_dalam:
		return
	if bot_dalam:
		bot._log("Craft: bot dalam base; keluar base untuk ke SmelterNeutral.")
		await gate.pergi_dan_guna_gate(true)
	else:
		bot._log("Craft: bot luar base; masuk base untuk ke SmelterNeutral.")
		await gate.pergi_dan_guna_gate(false)
	if _dalam_base_fizik(_pos_bot()) != s_dalam:
		bot._log("Craft: belum berada di sisi base SmelterNeutral; teruskan laluan nav.")

func kira_inventori(id_item: String) -> int:
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func kira_output_steel() -> int:
	var k = NetworkManager.smelter_tersimpan
	if typeof(k) != TYPE_DICTIONARY:
		return 0
	var total := 0
	for e in k.get("hasil", []):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == bot.ID_STEEL:
			total += int(e.get("kuantiti", 0))
	return total

func smelter_sedang() -> bool:
	var k = NetworkManager.smelter_tersimpan
	return typeof(k) == TYPE_DICTIONARY and bool(k.get("sedang", false))

func sahkan_craft_siap() -> void:
	if bot._steel_diminta <= 0:
		return
	if smelter_sedang():
		bot._log("Smelter masih craft; semak lagi nanti (diminta=%d)" % bot._steel_diminta)
		return
	bot._log("Craft Steel siap masuk output: +%d (output kini %d/%d). Output dibiarkan untuk pemain." % [bot._steel_diminta, kira_output_steel(), bot.SASARAN_STEEL])
	bot._steel_diminta = 0

func craft_steel_di_base() -> String:
	sahkan_craft_siap()
	if not is_instance_valid(bot._smelter) or not _smelter_neutral_sah(bot._smelter):
		cari_smelter()
	if bot._smelter == null:
		bot._log("Craft: tiada SmelterNeutral sah; kekal posisi.")
		return "tiada_smelter"
	if smelter_sedang():
		bot._log("Smelter sedang craft; jangan tunggu, teruskan kitaran (semak semula bila ada SmelterNeutral)")
		return "smelter_sedang"
	var output := kira_output_steel()
	var perlu: int = bot.SASARAN_STEEL - output
	if perlu <= 0:
		bot._log("Output Steel sudah cukup (%d/%d); tak perlu craft." % [output, bot.SASARAN_STEEL])
		return "cukup"
	var besi := kira_inventori(bot.ID_BESI)
	var ais := kira_inventori(bot.ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(bot.BESI_PER_STEEL))), int(floor(float(ais) / float(bot.AIS_PER_STEEL))))
	var minta := mini(perlu, boleh)
	if minta <= 0:
		bot._log("Bahan tak cukup untuk top-up Steel (output=%d/%d besi=%d/%d ais=%d/%d)" % [output, bot.SASARAN_STEEL, besi, bot.BESI_PER_STEEL * perlu, ais, bot.AIS_PER_STEEL * perlu])
		return "bahan_tak_cukup"
	bot._log("Top-up Steel: output=%d/%d, craft %d (besi=%d ais=%d)" % [output, bot.SASARAN_STEEL, minta, besi, ais])
	var titik: Vector2 = _titik_smelter(bot._smelter)
	await _pastikan_sisi_base(titik)
	if bot.bot_nav_smelter == null:
		bot._log("Craft: nav smelter tiada; kekal posisi.")
		return "gagal_jalan"
	var mod := _mod_nav_ikut_posisi(titik)
	bot._log("Jalan ke smelter (%.0f, %.0f) untuk craft %d Steel (mod=%s)" % [titik.x, titik.y, minta, mod])
	var tiba: bool = await bot.bot_nav_smelter.pergi_ke(titik, {"mod": mod, "julat": 10.0, "maks": 45.0, "label": "smelter"})
	if not tiba:
		bot.bot_input_smelter.lepas_semua_wasd()
		bot._log("Craft: gagal sampai SmelterNeutral di (%.0f, %.0f); kekal posisi." % [titik.x, titik.y])
		return "gagal_jalan"
	bot.bot_input_smelter.lepas_semua_wasd()
	NetworkManager.smelter_aksi({"aksi": "pilih_resipi", "resipi": bot.RESIPI_STEEL, "kuantiti": minta})
	await bot.get_tree().physics_frame
	NetworkManager.smelter_aksi({"aksi": "craft", "resipi": bot.RESIPI_STEEL, "kuantiti": minta})
	bot._steel_diminta += minta
	bot._log("Craft %d Steel dihantar (smelter_aksi). TAK tunggu, TAK ambil output; teruskan kitaran." % minta)
	await bot.get_tree().physics_frame
	return "craft_dihantar"


func reset_fasa() -> void:
	pass

func tick() -> String:
	return await jalankan_state()
