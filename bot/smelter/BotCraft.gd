extends RefCounted

var bot: Node

func _init(b: Node) -> void:
	bot = b

func jalankan_state() -> String:
	if not bot._di_base():
		return "bukan_base"
	sahkan_craft_siap()
	var output := kira_output_steel()
	var need: int = int(bot.SASARAN_STEEL) - output
	if need <= 0:
		bot._log("Output Steel %d/%d; cukup, tak perlu craft." % [output, bot.SASARAN_STEEL])
		return "cukup"
	var besi := kira_inventori(bot.ID_BESI)
	var ais := kira_inventori(bot.ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(bot.BESI_PER_STEEL))), int(floor(float(ais) / float(bot.AIS_PER_STEEL))))
	if boleh <= 0:
		bot._log("Bahan tak cukup untuk craft Steel (besi=%d ais=%d)." % [besi, ais])
		return "bahan_tak_cukup"
	await craft_steel_di_base()
	return "craft_dihantar"

func cari_smelter() -> void:
	bot._smelter = null
	if bot._level != null:
		bot._smelter = bot._level.get_node_or_null("Y_Sort_Container/SmelterNeutral") as Node2D
	if bot._smelter != null:
		bot._log("Smelter dijumpai di (%.0f, %.0f)" % [bot._smelter.global_position.x, bot._smelter.global_position.y])
func kira_inventori(id_item: String) -> int:
	for e in NetworkManager.inventori_tersimpan:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == id_item:
			return int(e.get("kuantiti", 0))
	return 0

func cukup_bahan_10() -> bool:
	return kira_inventori(bot.ID_BESI) >= bot.BESI_PER_STEEL * bot.SASARAN_STEEL and kira_inventori(bot.ID_AIS) >= bot.AIS_PER_STEEL * bot.SASARAN_STEEL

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

func tunggu_smelter_siap(minta: int) -> void:
	var akhir := Time.get_ticks_msec() + int((maxi(minta, 1) * 8 + 20) * 1000)
	while Time.get_ticks_msec() < akhir:
		if NetworkManager.socket == null:
			return
		var k = NetworkManager.smelter_tersimpan
		if typeof(k) == TYPE_DICTIONARY and not bool(k.get("sedang", false)):
			return
		await bot._tunggu(0.5)
	bot._log("Amaran: tunggu smelter tamat masa")

func sahkan_craft_siap() -> void:
	if bot._steel_diminta <= 0:
		return
	if smelter_sedang():
		bot._log("Smelter masih craft; semak lagi nanti (diminta=%d)" % bot._steel_diminta)
		return
	bot._log("Craft Steel siap masuk output: +%d (output kini %d/%d). Output dibiarkan untuk pemain." % [bot._steel_diminta, kira_output_steel(), bot.SASARAN_STEEL])
	bot._steel_diminta = 0

func craft_steel_di_base() -> void:
	sahkan_craft_siap()
	if not is_instance_valid(bot._smelter):
		cari_smelter()
	if bot._smelter == null:
		bot._log("Smelter tidak dijumpai; langkau craft")
		return
	if smelter_sedang():
		bot._log("Smelter sedang craft; jangan tunggu, teruskan kitaran (semak semula bila balik base)")
		return
	var output := kira_output_steel()
	var perlu: int = bot.SASARAN_STEEL - output
	if perlu <= 0:
		bot._log("Output Steel sudah cukup (%d/%d); tak perlu craft." % [output, bot.SASARAN_STEEL])
		return
	var besi := kira_inventori(bot.ID_BESI)
	var ais := kira_inventori(bot.ID_AIS)
	var boleh := mini(int(floor(float(besi) / float(bot.BESI_PER_STEEL))), int(floor(float(ais) / float(bot.AIS_PER_STEEL))))
	var minta := mini(perlu, boleh)
	if minta <= 0:
		bot._log("Bahan tak cukup untuk top-up Steel (output=%d/%d besi=%d/%d ais=%d/%d)" % [output, bot.SASARAN_STEEL, besi, bot.BESI_PER_STEEL * perlu, ais, bot.AIS_PER_STEEL * perlu])
		return
	bot._log("Top-up Steel: output=%d/%d, craft %d (besi=%d ais=%d)" % [output, bot.SASARAN_STEEL, minta, besi, ais])
	var titik: Vector2 = bot._smelter.global_position + Vector2(0.0, 18.0)
	bot._log("Jalan ke smelter (%.0f, %.0f) untuk craft %d Steel" % [titik.x, titik.y, minta])
	await bot.bot_nav_smelter.pergi_ke(titik, {"julat": 10.0, "maks": 12.0, "label": "smelter"})
	bot.bot_input_smelter.lepas_semua_wasd()
	NetworkManager.smelter_aksi({"aksi": "pilih_resipi", "resipi": bot.RESIPI_STEEL, "kuantiti": minta})
	await bot.get_tree().physics_frame
	NetworkManager.smelter_aksi({"aksi": "craft", "resipi": bot.RESIPI_STEEL, "kuantiti": minta})
	bot._steel_diminta += minta
	bot._log("Craft %d Steel dihantar (smelter_aksi). TAK tunggu, TAK ambil output; teruskan kitaran." % minta)
	await bot.get_tree().physics_frame


func reset_fasa() -> void:
	pass

func tick() -> String:
	return await jalankan_state()
