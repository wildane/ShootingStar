extends Node2D

# Ujian Scrap kapal musnah (HP 0):
#   - butang Scrap hanya muncul bila pemain dekat kapal musnah di LUAR factory
#   - tidak muncul bila kapal hidup atau kapal di dalam factory
#   - ikon Scrap generik merah (semua piksel terlihat merah) untuk semua kapal
#   - tekan Scrap: animasi demolish berjalan (AksiSekatGerak + progress),
#     kapal masih ada semasa animasi dan hilang pada penghujung animasi
#   - bahan 10% binaan asal dipulangkan (bundarkan ke bawah):
#       Small: 2 Steel + 1 Raw Silica; Mining: 2 Steel + 1 Raw Silica + 0 Ice
#   - kapal musnah di dalam factory tidak boleh di-scrap dan masih boleh
#     dibaiki melalui tab Repair

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _pemain(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	pemain.add_to_group("Player")
	ibu.add_child(pemain)
	pemain.global_position = pos
	return pemain


func _set_bahan(steel: int, silica: int, ice: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []
	for data in [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
			["item_0002", "Meteorite Ice", ice]]:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _kemas(kapal: Node2D) -> void:
	kapal.call("_process", 1.0 / 60.0)
	kapal.call("_segarkan_butang")
	await _tunggu_saat(0.25)


func _ikon_merah_semua(tex: Texture2D) -> bool:
	if tex == null:
		return false
	var img: Image = tex.get_image()
	if img == null:
		return false
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var ada: bool = false
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a <= 0.02:
				continue
			ada = true
			if c.r <= c.g or c.r <= c.b:
				return false
	return ada


func _tunggu_saat(saat: float) -> void:
	await get_tree().create_timer(saat).timeout


func _jalan() -> void:
	var inv := get_node("/root/InventoryManager")
	_set_bahan(0, 0, 0)

	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	await get_tree().process_frame

	var kapal: Node2D = KAPAL_KECIL.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2.ZERO
	var pemain: CharacterBody2D = _pemain(self, Vector2(0.0, 26.0))
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame

	var butang_board: Button = kapal.get("_butang_board")
	var butang_scrap: Button = kapal.get("_butang_scrap")
	_semak(absf(float(kapal.JARAK_SCRAP) - 28.0) <= 0.001 \
		and absf(float(kapal.JARAK_DEKAT) - 56.0) <= 0.001 \
		and float(kapal.JARAK_SCRAP) < float(kapal.JARAK_DEKAT),
		"j0: jarak Scrap dekat %.0f px, jarak boarding kekal %.0f px"
		% [float(kapal.JARAK_SCRAP), float(kapal.JARAK_DEKAT)])
	_semak(butang_scrap != null and is_instance_valid(butang_scrap),
		"b0: butang Scrap wujud")
	_semak(butang_scrap != null and butang_scrap.custom_minimum_size == Vector2(46.0, 46.0) \
		and butang_scrap.custom_minimum_size == butang_board.custom_minimum_size,
		"b1: saiz butang Scrap sama dengan butang Board (46 x 46)")
	_semak(butang_scrap != null and not butang_scrap.visible,
		"b2: kapal hidup -> butang Scrap tidak muncul")
	_semak(butang_board.visible, "b3: kapal hidup dekat pemain -> butang Board kekal muncul")

	# Kapal musnah di luar factory.
	kapal.call("take_damage", 50.0)
	await get_tree().process_frame
	await _kemas(kapal)
	_semak(bool(kapal.get("_rosak")) and float(kapal.get("hp")) <= 0.0,
		"r1: kapal ujian musnah (HP 0)")
	_semak(butang_scrap.visible and not butang_board.visible,
		"r2: kapal musnah di luar factory + pemain dekat -> butang Scrap muncul, Board tersembunyi")
	_semak(butang_scrap.tooltip_text == "Scrap", "r3: tooltip butang Scrap (%s)" % butang_scrap.tooltip_text)
	_semak(butang_scrap.icon == kapal.IKON_SCRAP
		and butang_scrap.icon.resource_path.ends_with("ikon_kapal_scrap_merah.png"),
		"r4: butang Scrap guna PNG generik kapal pecah merah (%s)" % butang_scrap.icon.resource_path)
	_semak(butang_scrap.icon.get_size() == Vector2(134.0, 134.0),
		"r5: saiz PNG ikon Scrap sama gaya ikon sedia ada (%.0fx%.0f)"
		% [butang_scrap.icon.get_size().x, butang_scrap.icon.get_size().y])
	_semak(_ikon_merah_semua(butang_scrap.icon),
		"r6: semua piksel ikon Scrap merah (tiada putih/grey)")
	var gaya_scrap := butang_scrap.get_theme_stylebox("normal") as StyleBoxFlat
	_semak(gaya_scrap != null and gaya_scrap.border_color.r > 0.9 \
		and gaya_scrap.border_color.g < 0.4 and gaya_scrap.border_color.b < 0.4,
		"r7: bingkai glow butang Scrap merah")

	# Pemain jauh: butang Scrap hilang dan scrap tidak boleh dilakukan.
	pemain.global_position = Vector2(0.0, 120.0)
	await _kemas(kapal)
	_semak(not butang_scrap.visible,
		"r8: pemain jauh -> butang Scrap hilang")
	kapal.call("_on_scrap")
	await get_tree().process_frame
	_semak(not bool(kapal.get("_sedang_scrap")) and is_instance_valid(kapal) \
		and kapal.get_node_or_null("AnimasiScrap") == null,
		"r8b: pemain jauh tidak boleh scrap (tiada animasi/kesan)")
	# Masih dalam julat boarding (56 px) tetapi jauh dari sentuhan Scrap (28 px).
	pemain.global_position = Vector2(0.0, 40.0)
	await _kemas(kapal)
	_semak(not butang_scrap.visible,
		"r8c: 40 px (masih julat boarding) -> butang Scrap tetap hilang")
	kapal.call("_on_scrap")
	await get_tree().process_frame
	_semak(not bool(kapal.get("_sedang_scrap")),
		"r8d: 40 px dari kapal musnah -> scrap tidak boleh")
	# Bukan dekat sempadan Scrap: 27 px keluar, 29 px hilang.
	pemain.global_position = Vector2(0.0, 27.0)
	await _kemas(kapal)
	_semak(butang_scrap.visible,
		"r8e: 27 px (hampir sentuh) -> butang Scrap muncul")
	pemain.global_position = Vector2(0.0, 29.0)
	await _kemas(kapal)
	_semak(not butang_scrap.visible,
		"r8f: 29 px (di luar JARAK_SCRAP) -> butang Scrap hilang")
	# Pemain dekat semula: butang Scrap muncul.
	pemain.global_position = Vector2(0.0, 26.0)
	await _kemas(kapal)
	_semak(butang_scrap.visible, "r9: pemain dekat semula -> butang Scrap muncul")

	# Kapal musnah di dalam factory: tidak boleh di-scrap, masih boleh repair.
	kapal.global_position = kilang.global_position
	pemain.global_position = kilang.global_position + Vector2(0.0, 26.0)
	await _kemas(kapal)
	_semak(not butang_scrap.visible and butang_scrap.disabled,
		"f1: kapal musnah di dalam factory -> butang Scrap tidak muncul")
	kapal.call("_on_scrap")
	await get_tree().process_frame
	_semak(not bool(kapal.get("_sedang_scrap")) and is_instance_valid(kapal) \
		and bool(kapal.get("_rosak")),
		"f2: kapal dalam factory tidak boleh di-scrap")
	kilang.call("_buka_menu")
	kilang.call("_pilih_tab", 1)
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(kilang.get("_kapal_repair") == kapal and bool(kilang.get("_hologram_aktif")) == false,
		"f3: kapal musnah dalam factory masih dikesan tab Repair")
	_set_bahan(25, 10, 0)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	kilang.call("_on_repair")
	await get_tree().process_frame
	_semak(absf(float(kapal.get("hp")) - float(kapal.get("hp_maks"))) <= 0.001 \
		and not bool(kapal.get("_rosak")),
		"f4: kapal dalam factory masih boleh dibaiki melalui tab Repair (HP %.1f)"
		% float(kapal.get("hp")))
	kilang.call("_tutup_menu")

	# Scrap kapal kecil di luar factory: animasi + 10% bahan.
	kapal.global_position = Vector2.ZERO
	pemain.global_position = Vector2(0.0, 26.0)
	kapal.call("take_damage", 50.0)
	await get_tree().process_frame
	await _kemas(kapal)
	_semak(butang_scrap.visible, "s0: kapal musnah di luar factory sedia untuk di-scrap")
	_set_bahan(0, 0, 0)
	butang_scrap.pressed.emit()
	await _tunggu_saat(0.25)
	_semak(bool(kapal.get("_sedang_scrap")) and not butang_scrap.visible,
		"s1: tekan Scrap -> animasi bermula, butang disembunyikan")
	_semak(kapal.get_node_or_null("AnimasiScrap") != null \
		and get_tree().get_first_node_in_group("AksiSekatGerak") != null,
		"s2: animasi demolish berjalan dan pemain disekat (AksiSekatGerak)")
	_semak(is_instance_valid(kapal) and kapal.is_inside_tree(),
		"s3: kapal masih ada semasa animasi berjalan")
	await _tunggu_saat(1.15)
	await get_tree().process_frame
	_semak(not is_instance_valid(kapal),
		"s4: kapal hilang pada penghujung animasi")
	_semak(inv.bilangan_item("item_0009") == 2 and inv.bilangan_item("item_0003") == 1 \
		and inv.bilangan_item("item_0002") == 0,
		"s5: Small Spaceship pulangkan 2 Steel + 1 Raw Silica (%d, %d, %d)"
		% [inv.bilangan_item("item_0009"), inv.bilangan_item("item_0003"),
			inv.bilangan_item("item_0002")])
	_semak(get_tree().get_first_node_in_group("AksiSekatGerak") == null,
		"s6: sekatan gerak dilepaskan selepas animasi tamat")

	# Scrap Mining Ship: ikon generik sama + 10% bahan (Ice 0.4 -> 0).
	_set_bahan(0, 0, 0)
	var lombong: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(lombong)
	lombong.global_position = Vector2(0.0, 200.0)
	pemain.global_position = Vector2(0.0, 226.0)
	await get_tree().process_frame
	lombong.set_physics_process(false)
	lombong.set_process(false)
	lombong.call("take_damage", 50.0)
	await get_tree().process_frame
	await _kemas(lombong)
	var scrap_lombong: Button = lombong.get("_butang_scrap")
	_semak(scrap_lombong != null and scrap_lombong.visible,
		"m1: Mining Ship musnah di luar factory -> butang Scrap muncul")
	_semak(scrap_lombong != null and scrap_lombong.icon.resource_path.ends_with("ikon_kapal_scrap_merah.png"),
		"m2: Mining Ship guna PNG ikon generik yang sama (%s)" % scrap_lombong.icon.resource_path)
	scrap_lombong.pressed.emit()
	await get_tree().process_frame
	await _tunggu_saat(1.15)
	await get_tree().process_frame
	_semak(not is_instance_valid(lombong),
		"m3: Mining Ship hilang selepas animasi scrap")
	_semak(inv.bilangan_item("item_0009") == 2 and inv.bilangan_item("item_0003") == 1 \
		and inv.bilangan_item("item_0002") == 0,
		"m4: Mining Ship pulangkan 2 Steel + 1 Raw Silica, Meteorite Ice 0 (%d, %d, %d)"
		% [inv.bilangan_item("item_0009"), inv.bilangan_item("item_0003"),
			inv.bilangan_item("item_0002")])

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
