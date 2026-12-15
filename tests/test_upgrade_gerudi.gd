extends Node2D

# Ujian tab Upgrade Space Factory dan upgrade gerudi Mining Ship:
#   - panel ada 3 tab: Build, Repair, Upgrade
#   - tab Upgrade kosong tanpa Mining Ship; kad muncul hanya bila Mining Ship
#     berada di dalam kilang
#   - bahan cukup membeli upgrade (Reinforced Drill) dan menandakan kapal
#   - upgrade kekal bila kapal keluar/masuk kilang dan ikut simpanan
#   - tanpa upgrade: gerudi tak cedera mob hidup dan tak lombong mayat; glow
#     V dan alur kekal biru
#   - selepas upgrade: glow V dan alur merah, gerudi cedera mob hidup dan
#     lombong mayat dengan drop biasa

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const MAYAT := preload("res://scene/Mob/MayatGalaxyFish.tscn")
const WARNA_KURANG := Color(1.0, 0.44, 0.44, 1.0)
const WARNA_CUKUP := Color(0.5, 0.95, 0.62, 1.0)

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _set_bahan(steel: int, silica: int, ice: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []
	for data in [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica],
			["item_0002", "Meteorite Ice", ice]]:
		if int(data[2]) > 0:
			inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})


func _jumlah_item(inv: Node) -> int:
	var jumlah: int = 0
	for entri in inv.get("senarai_barang"):
		jumlah += int(entri.get("kuantiti", 0))
	return jumlah


func _tekan_tab(kilang: Node, indeks: int) -> void:
	var butang: Array = kilang.get("_butang_tab")
	(butang[indeks] as Button).pressed.emit()


func _peta_label(kad: Dictionary) -> Dictionary:
	var peta: Dictionary = {}
	for baris in kad["bahan"]:
		var label: Label = baris["label"]
		peta[str(baris["nama"])] = label.text
	return peta


func _buat_kapal(scene: PackedScene, ibu: Node2D, pos: Vector2) -> Node2D:
	var kapal: Node2D = scene.instantiate()
	ibu.add_child(kapal)
	kapal.global_position = pos
	kapal.set_physics_process(false)
	kapal.set_process(false)
	return kapal


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _buat_husk(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	ibu.add_child(husk)
	husk.global_position = pos
	husk.set("zona_batas", Rect2(-5000.0, -5000.0, 10000.0, 10000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 0.0)
	husk.set("jarak_tembak", -1.0)
	husk.set("max_hp", 5)
	husk.set("hp", 5)
	husk.set_physics_process(false)
	husk.set_process(false)
	return husk


func _merah(warna: Color) -> bool:
	return warna.r > 0.9 and warna.r > warna.g + 0.3 and warna.r > warna.b + 0.3


func _biru(warna: Color) -> bool:
	return warna.b > 0.9 and warna.b > warna.r + 0.3 and warna.g > warna.r


func _jalan() -> void:
	var inv := get_node("/root/InventoryManager")
	_set_bahan(0, 0, 0)

	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame

	var tab: Array = kilang.get("_butang_tab")
	var kad_u: Dictionary = kilang.get("_kad_upgrade")
	var panel_u: PanelContainer = kad_u["panel"]
	var butang: Button = kilang.get("_butang_craft")
	_semak(tab.size() == 3 and (tab[0] as Button).text == "Build"
		and (tab[1] as Button).text == "Repair" and (tab[2] as Button).text == "Upgrade",
		"u1: panel ada 3 tab Build, Repair, Upgrade")
	_semak(panel_u != null and not panel_u.visible
		and absf(panel_u.size.y - 68.0) <= 0.01,
		"u2: kad Upgrade tersembunyi dan 68 px (%.1f)" % panel_u.size.y)

	# Tanpa kapal: tab Upgrade kosong dan butang mati.
	_tekan_tab(kilang, 2)
	await get_tree().process_frame
	_semak(not panel_u.visible and kilang.get("_kapal_upgrade") == null
		and butang.disabled and butang.text == "Upgrade",
		"u3: tanpa kapal -> tiada kad Upgrade, butang Upgrade mati")
	_set_bahan(10, 6, 2)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(not panel_u.visible and butang.disabled,
		"u4: bahan cukup tanpa Mining Ship -> kad dan butang tetap mati")

	# Kapal kecil dalam kilang: bukan Mining Ship -> kad Upgrade tetap tiada.
	var kecil: Node2D = _buat_kapal(KAPAL_KECIL, self, kilang.global_position)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(kilang.get("_kapal_repair") == kecil and kilang.get("_kapal_upgrade") == null
		and not panel_u.visible and butang.disabled,
		"u5: Small Spaceship dalam kilang -> tiada kad Upgrade")
	kecil.queue_free()
	await get_tree().process_frame

	# Mining Ship dalam kilang: kad Upgrade keluar.
	var lombong: Node2D = _buat_kapal(KAPAL_LOMBONG, self, kilang.global_position)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(kilang.get("_kapal_upgrade") == lombong and panel_u.visible,
		"u6: Mining Ship dalam kilang -> kad Upgrade kelihatan")
	_semak((kad_u["nama"] as Label).text == "Reinforced Drill",
		"u7: nama upgrade (%s)" % (kad_u["nama"] as Label).text)
	_semak((kad_u["ikon"] as TextureRect).texture.resource_path.contains("mining_ship.png"),
		"u8: ikon kad Upgrade guna PNG Mining Ship")
	var label_map: Dictionary = _peta_label(kad_u)
	_semak(label_map.get("Steel", "") == "Steel 10/10"
		and label_map.get("Raw Silica", "") == "Raw Silica 6/6"
		and label_map.get("Meteorite Ice", "") == "Meteorite Ice 2/2",
		"u9: kos upgrade Steel 10, Raw Silica 6, Meteorite Ice 2 (%s)" % str(label_map))
	var status_u: Label = kad_u["status"]
	_semak(status_u.text == "Ready" and status_u.get_theme_color("font_color").is_equal_approx(WARNA_CUKUP)
		and not butang.disabled and butang.text == "Upgrade",
		"u10: bahan cukup -> status Ready dan butang Upgrade aktif")

	# Bahan kurang sedikit: masih mati.
	_set_bahan(9, 6, 2)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(butang.disabled and status_u.text == "Not enough materials"
		and status_u.get_theme_color("font_color").is_equal_approx(WARNA_KURANG),
		"u11: bahan kurang -> butang Upgrade mati dan status merah")
	butang.pressed.emit()
	await get_tree().process_frame
	_semak(not bool(lombong.call("sudah_upgrade_gerudi")),
		"u12: bahan kurang tidak membeli upgrade")

	# Beli upgrade.
	_set_bahan(10, 6, 2)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	butang.pressed.emit()
	await get_tree().process_frame
	_semak(bool(lombong.call("sudah_upgrade_gerudi")),
		"u13: tekan Upgrade -> Mining Ship ditanda sudah di-upgrade")
	_semak(inv.bilangan_item("item_0009") == 0 and inv.bilangan_item("item_0003") == 0
		and inv.bilangan_item("item_0002") == 0,
		"u14: bahan upgrade ditolak (Steel 0, Raw Silica 0, Ice 0)")
	_semak(status_u.text == "Upgraded" and butang.disabled and panel_u.visible,
		"u15: kad tunjuk status Upgraded dan butang Upgrade mati")
	var gerudi: Node2D = lombong.get("_gerudi")
	_semak(gerudi != null and _merah(gerudi.get("warna")) and _merah(gerudi.get("warna_alur")),
		"u16: glow V dan alur gerudi bertukar merah (%s, %s)"
		% [str(gerudi.get("warna")), str(gerudi.get("warna_alur"))])
	gerudi.set("hidup", true)
	var bentuk: Dictionary = gerudi.call("glow_v")
	_semak(absf(float(bentuk.get("lebar_pangkal", 0.0)) - 9.0) <= 0.001
		and bentuk.has("kiri") and bentuk.has("kanan"),
		"u17: bentuk glow V tidak berubah (lebar 9 px)")
	gerudi.set("hidup", false)

	# Upgrade kekal bila keluar/masuk kilang.
	lombong.global_position = kilang.global_position + Vector2(300.0, 0.0)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(kilang.get("_kapal_upgrade") == null and not panel_u.visible and butang.disabled,
		"u18: Mining Ship keluar -> kad Upgrade hilang, butang mati")
	lombong.global_position = kilang.global_position
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak(kilang.get("_kapal_upgrade") == lombong and panel_u.visible
		and status_u.text == "Upgraded" and butang.disabled,
		"u19: Mining Ship masuk semula -> status Upgraded kekal dan butang mati")

	# Upgrade ikut simpanan.
	var data_simpan: Dictionary = lombong.get_node("SaveComponent").get_data()
	_semak(bool(data_simpan.get("upgrade_gerudi", false)),
		"u20: data simpanan menyimpan upgrade_gerudi = true")
	var kapal_simpan: Node2D = _buat_kapal(KAPAL_LOMBONG, self, Vector2(2000.0, 0.0))
	await get_tree().process_frame
	kapal_simpan.call("pakai_data_simpanan_tambahan", data_simpan)
	_semak(bool(kapal_simpan.call("sudah_upgrade_gerudi"))
		and _merah((kapal_simpan.get("_gerudi") as Node2D).get("warna")),
		"u21: kapal dimuat semula daripada simpanan kekal di-upgrade dan merah")

	# Kapal musnah (HP 0): upgrade hilang dan warna kembali biru.
	kapal_simpan.call("take_damage", 100.0)
	await get_tree().process_frame
	_semak(not bool(kapal_simpan.call("sudah_upgrade_gerudi"))
		and _biru((kapal_simpan.get("_gerudi") as Node2D).get("warna")),
		"u22: kapal musnah -> upgrade hilang dan gerudi kembali biru")

	# Kapal tanpa upgrade: biru dan tidak boleh cedera mob / lombong mayat.
	var kapal: Node2D = _buat_kapal(KAPAL_LOMBONG, self, Vector2.ZERO)
	await get_tree().process_frame
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	var gerudi_biru: Node2D = kapal.get("_gerudi")
	_semak(_biru(gerudi_biru.get("warna")) and _biru(gerudi_biru.get("warna_alur")),
		"g1: kapal tanpa upgrade, glow V dan alur kekal biru (%s, %s)"
		% [str(gerudi_biru.get("warna")), str(gerudi_biru.get("warna_alur"))])

	# Mob hidup dekat hujung gerudi: tanpa upgrade tidak cedera.
	var husk: CharacterBody2D = _buat_husk(self, Vector2(0.0, -19.0))
	var mayat: Area2D = MAYAT.instantiate()
	mayat.set("jumlah_harvest", 2)
	add_child(mayat)
	mayat.global_position = Vector2(900.0, 900.0)
	await get_tree().process_frame
	_lombong(kapal, 1.0)
	_semak(int(husk.get("hp")) == 5 and kapal.get("_sasaran_lombong") == null,
		"g2: tanpa upgrade gerudi tidak mencederakan mob hidup (HP %d)" % int(husk.get("hp")))
	husk.global_position = Vector2(900.0, 900.0)

	# Mayat mob dekat hujung gerudi: tanpa upgrade tidak dilombong.
	mayat.global_position = Vector2(0.0, -28.0)
	await get_tree().process_frame
	var jumlah_awal: int = _jumlah_item(inv)
	_lombong(kapal, 1.0)
	_semak(int(mayat.call("baki_harvest")) == 2 and _jumlah_item(inv) == jumlah_awal
		and kapal.get("_sasaran_lombong") == null,
		"g3: tanpa upgrade gerudi tidak melombong mayat mob")

	# Pasang upgrade: gerudi cedera mob hidup.
	kapal.call("pasang_upgrade_gerudi")
	_semak(_merah(gerudi_biru.get("warna")) and _merah(gerudi_biru.get("warna_alur")),
		"g4: selepas upgrade glow V dan alur menjadi merah")
	mayat.global_position = Vector2(900.0, -900.0)
	husk.global_position = Vector2(0.0, -19.0)
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(husk.get("hp")) == 4 and kapal.get("_sasaran_lombong") == husk,
		"g5: selepas upgrade gerudi mencederakan mob hidup (HP 5 -> %d)" % int(husk.get("hp")))

	# Upgrade: gerudi melombong mayat mob dan dapat drop macam biasa.
	husk.global_position = Vector2(900.0, 900.0)
	mayat.global_position = Vector2(0.0, -28.0)
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(mayat.call("baki_harvest")) == 1 and _jumlah_item(inv) == jumlah_awal + 1,
		"g6: selepas upgrade satu ketukan melombong mayat dan beri 1 drop")
	_lombong(kapal, 0.6)
	_semak(int(mayat.call("baki_harvest")) == 0 and _jumlah_item(inv) == jumlah_awal + 2
		and mayat.is_queued_for_deletion(),
		"g7: ketukan kedua menghabiskan mayat dan beri drop terakhir")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
