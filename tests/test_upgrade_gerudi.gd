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
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const LEBAN := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PIRANHA := preload("res://scene/Mob/Piranha/Piranha.tscn")
const PUTTER := preload("res://scene/Mob/PutterFish/PutterFish.tscn")
const BOS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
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


func _jumlah_simpanan(kapal: Node) -> int:
	var jumlah: int = 0
	for entri in kapal.get("simpanan"):
		jumlah += int(entri.get("kuantiti", 0))
	return jumlah


func _hp_mob(mob: Node) -> int:
	if "hp" in mob:
		return int(mob.get("hp"))
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and "hp" in hc:
		return int(hc.get("hp"))
	return -1


func _mob_mati(mob: Node) -> bool:
	if mob == null or not is_instance_valid(mob):
		return true
	if "sedang_mati" in mob and bool(mob.get("sedang_mati")):
		return true
	if "is_dying" in mob and bool(mob.get("is_dying")):
		return true
	return _hp_mob(mob) <= 0


## Pindahkan semua mayat (kecuali mayat ujian asal) jauh dari gerudi supaya
## mayat baharu daripada mob yang mati tidak mengganggu ketukan seterusnya.
func _jauhkan_mayat(kecuali: Node = null) -> void:
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m == kecuali or not (m is Node2D) or not is_instance_valid(m):
			continue
		(m as Node2D).global_position = Vector2(1400.0, 1400.0)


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


func _tetapkan_husk(husk: CharacterBody2D, pos: Vector2, max_hp: int) -> void:
	husk.global_position = pos
	husk.set("zona_batas", Rect2(-5000.0, -5000.0, 10000.0, 10000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 0.0)
	husk.set("jarak_tembak", -1.0)
	husk.set("hp", max_hp)
	husk.set_physics_process(false)
	husk.set_process(false)


func _buat_husk(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", 5)
	ibu.add_child(husk)
	_tetapkan_husk(husk, pos, 5)
	return husk


func _buat_raider(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("max_hp", 3)
	ibu.add_child(raider)
	_tetapkan_husk(raider, pos, 3)
	raider.set("_dalam_teleport", false)
	return raider


func _buat_mob_hp(scene: PackedScene, ibu: Node2D, pos: Vector2, max_hp: int) -> Node2D:
	var mob: Node2D = scene.instantiate()
	ibu.add_child(mob)
	mob.global_position = pos
	mob.set_physics_process(false)
	mob.set_process(false)
	if "max_hp" in mob:
		mob.set("max_hp", max_hp)
	if "hp" in mob:
		mob.set("hp", max_hp)
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null:
		if "max_hp" in hc:
			hc.set("max_hp", max_hp)
		if "hp" in hc:
			hc.set("hp", max_hp)
	return mob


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

	# Kapal kecil dalam kilang: tab Upgrade tunjuk 4 kad upgrade Small Ship.
	var kecil: Node2D = _buat_kapal(KAPAL_KECIL, self, kilang.global_position)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	var kad_kecil: Array = kilang.get("_kad_upgrade_kecil_senarai")
	_semak(kilang.get("_kapal_repair") == kecil and kilang.get("_kapal_upgrade") == kecil
		and str(kilang.get("_mod_upgrade")) == "kecil"
		and kad_kecil.size() == 4 and (kad_kecil[0]["panel"] as Control).visible
		and not panel_u.visible and butang.disabled,
		"u5: Small Spaceship dalam kilang -> 4 kad upgrade kapal kecil, kad Mining Ship tersembunyi")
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
	_semak((kad_u["ikon"] as TextureRect).texture.resource_path \
			.ends_with("icons/upgrade_reinforced_drill.png"),
		"u8: ikon kad Upgrade guna PNG gerudi merah (upgrade_reinforced_drill.png)")
	var label_map: Dictionary = _peta_label(kad_u)
	_semak(label_map.get("Steel", "") == "Steel 10/10"
		and label_map.get("Raw Silica", "") == "Raw Silica 6/6"
		and label_map.get("Meteorite Ice", "") == "Meteorite Ice 2/2",
		"u9: kos upgrade Steel 10, Raw Silica 6, Meteorite Ice 2 (%s)" % str(label_map))
	var status_u: Label = kad_u["status"]
	# Tap pertama kad: pilih kad dahulu (popup belum buka), kemudian butang aktif.
	var klik_u := InputEventMouseButton.new()
	klik_u.button_index = MOUSE_BUTTON_LEFT
	klik_u.pressed = true
	panel_u.gui_input.emit(klik_u)
	await get_tree().process_frame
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
	var popup_sah: Control = kilang.get("_popup_pengesahan")
	_semak(not bool(lombong.call("sudah_upgrade_gerudi")) \
		and (popup_sah == null or not popup_sah.visible),
		"u12: bahan kurang -> butang mati tidak buka popup pengesahan dan tidak membeli upgrade")

	# Beli upgrade: tekan Upgrade -> popup pengesahan -> tekan Upgrade dalam popup.
	_set_bahan(10, 6, 2)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	butang.pressed.emit()
	await get_tree().process_frame
	var sah_tampil: bool = popup_sah != null and popup_sah.visible \
		and not bool(lombong.call("sudah_upgrade_gerudi"))
	_semak(sah_tampil, "u12b: tekan Upgrade -> popup pengesahan keluar dahulu, belum beli")
	(kilang.get("_butang_sah_pengesahan") as Button).pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(bool(lombong.call("sudah_upgrade_gerudi")) and not popup_sah.visible,
		"u13: sahkan Upgrade -> Mining Ship ditanda sudah di-upgrade")
	_semak(inv.bilangan_item("item_0009") == 0 and inv.bilangan_item("item_0003") == 0
		and inv.bilangan_item("item_0002") == 0,
		"u14: bahan upgrade ditolak (Steel 0, Raw Silica 0, Ice 0)")
	_semak(status_u.text == "Max Level" and butang.disabled and panel_u.visible,
		"u15: kad tunjuk status Max Level dan butang Upgrade mati")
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
		and status_u.text == "Max Level" and butang.disabled,
		"u19: Mining Ship masuk semula -> status Max Level kekal dan butang mati")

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

	# Mayat mob disimpan jauh dahulu, hanya dibawa dekat semasa ujian mayat.
	var mayat: Area2D = MAYAT.instantiate()
	mayat.set("jumlah_harvest", 2)
	add_child(mayat)
	mayat.global_position = Vector2(900.0, 900.0)
	await get_tree().process_frame

	# Semua jenis mob hidup, jauh dari gerudi buat masa ini.
	var husk: CharacterBody2D = _buat_husk(self, Vector2(900.0, 900.0))
	var raider: CharacterBody2D = _buat_raider(self, Vector2(900.0, 900.0))
	var lebah: Node2D = _buat_mob_hp(LEBAN, self, Vector2(900.0, 900.0), 3)
	var piranha: Node2D = _buat_mob_hp(PIRANHA, self, Vector2(900.0, 900.0), 3)
	var putter: Node2D = _buat_mob_hp(PUTTER, self, Vector2(900.0, 900.0), 3)
	var bos: Node2D = _buat_mob_hp(BOS, self, Vector2(900.0, 900.0), 3)
	await get_tree().process_frame
	await get_tree().physics_frame
	var senarai_mob: Array = [
		["husk", husk], ["raider", raider], ["lebah", lebah],
		["piranha", piranha], ["putter", putter], ["bos", bos],
	]

	# Tanpa upgrade: tiada mob hidup cedera walaupun gerudi menyentuhnya.
	var semua_tak_cedera: bool = true
	for item in senarai_mob:
		var mob: Node2D = item[1]
		mob.set_physics_process(false)
		mob.set_process(false)
		var hp_awal_mob: int = _hp_mob(mob)
		mob.global_position = Vector2(0.0, -19.0)
		await get_tree().process_frame
		_lombong(kapal, 0.8)
		if _hp_mob(mob) != hp_awal_mob or _mob_mati(mob):
			semua_tak_cedera = false
			print("  tanpa upgrade cedera: ", item[0], " hp=", _hp_mob(mob))
		mob.global_position = Vector2(900.0, 900.0)
	await get_tree().process_frame
	_lombong(kapal, 0.2)
	_semak(semua_tak_cedera and kapal.get("_sasaran_lombong") == null,
		"g2: tanpa upgrade gerudi tidak mencederakan mana-mana mob hidup")

	# Mayat mob dekat hujung gerudi: tanpa upgrade tidak dilombong.
	mayat.global_position = Vector2(0.0, -28.0)
	await get_tree().process_frame
	var jumlah_awal: int = _jumlah_item(inv)
	var simpanan_awal: int = _jumlah_simpanan(kapal)
	_lombong(kapal, 1.0)
	_semak(int(mayat.call("baki_harvest")) == 2 and _jumlah_item(inv) == jumlah_awal
		and _jumlah_simpanan(kapal) == simpanan_awal
		and kapal.get("_sasaran_lombong") == null,
		"g3: tanpa upgrade gerudi tidak melombong mayat mob")

	# Pasang upgrade: gerudi cedera mob hidup.
	kapal.call("pasang_upgrade_gerudi")
	_semak(_merah(gerudi_biru.get("warna")) and _merah(gerudi_biru.get("warna_alur")),
		"g4: selepas upgrade glow V dan alur menjadi merah")
	mayat.global_position = Vector2(900.0, -900.0)
	await get_tree().process_frame

	# Husk: jarak sentuh fizikal kapal-mob (~29 px) mesti tetap kena, dan
	# damage mesti berulang setiap ketukan sehingga husk mati.
	_tetapkan_husk(husk, Vector2(0.0, -29.0), 5)
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(husk.get("hp")) == 2 and kapal.get("_sasaran_lombong") == husk,
		"g5: selepas upgrade gerudi cedera husk 3 damage pada jarak sentuh (HP 5 -> %d)" % int(husk.get("hp")))
	_lombong(kapal, 0.6)
	_semak(_mob_mati(husk), "g5b: ketukan kedua habiskan HP husk (HP %d)" % int(husk.get("hp")))
	husk.global_position = Vector2(900.0, 900.0)
	_jauhkan_mayat(mayat)

	# Setiap jenis mob lain, termasuk neutral (lebah) dan passive (pufferfish):
	# HP berkurang berulang dan akhirnya mati.
	var semua_mati: bool = true
	var neutral_passive_cedera: bool = true
	for i in range(1, senarai_mob.size()):
		var nama_mob: String = str(senarai_mob[i][0])
		var mob: Node2D = senarai_mob[i][1]
		mob.global_position = Vector2(0.0, -19.0)
		await get_tree().process_frame
		var hp_awal_mob: int = _hp_mob(mob)
		_lombong(kapal, 0.6)
		var hp_selepas_satu: int = _hp_mob(mob)
		_lombong(kapal, 2.4)
		var mati: bool = _mob_mati(mob)
		print("  %s: hp awal=%d, selepas 1 ketukan=%d, mati=%s, hp akhir=%d"
			% [nama_mob, hp_awal_mob, hp_selepas_satu, str(mati), _hp_mob(mob)])
		if hp_selepas_satu >= hp_awal_mob or not mati:
			semua_mati = false
			if nama_mob == "lebah" or nama_mob == "putter":
				neutral_passive_cedera = false
		mob.global_position = Vector2(900.0, 900.0)
		_jauhkan_mayat(mayat)
		await get_tree().process_frame
		_lombong(kapal, 0.2)
	_semak(semua_mati, "g5d: raider, lebah, piranha, putterfish dan bos cedera berulang lalu mati")
	_semak(neutral_passive_cedera, "g5e: lebah neutral dan pufferfish passive turut dicederakan gerudi")

	# Upgrade: gerudi melombong mayat mob; drop masuk inventori KAPAL, bukan
	# beg pemain.
	await get_tree().process_frame
	_lombong(kapal, 0.2)
	var jumlah_pemain_awal: int = _jumlah_item(inv)
	var jumlah_kapal_awal: int = _jumlah_simpanan(kapal)
	mayat.global_position = Vector2(0.0, -28.0)
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(mayat.call("baki_harvest")) == 1
		and _jumlah_simpanan(kapal) == jumlah_kapal_awal + 1
		and _jumlah_item(inv) == jumlah_pemain_awal,
		"g6: lombong mayat -> 1 drop masuk inventori kapal, bukan pemain (kapal %d, pemain %d)"
		% [_jumlah_simpanan(kapal), _jumlah_item(inv)])
	_lombong(kapal, 0.6)
	_semak(int(mayat.call("baki_harvest")) == 0
		and _jumlah_simpanan(kapal) == jumlah_kapal_awal + 2
		and _jumlah_item(inv) == jumlah_pemain_awal
		and mayat.is_queued_for_deletion(),
		"g7: ketukan kedua habiskan mayat -> drop ke inventori kapal, pemain tidak berubah")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
