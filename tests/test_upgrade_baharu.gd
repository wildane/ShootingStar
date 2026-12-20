extends Node2D

# Ujian upgrade Mining Ship sistem level 1-10, ikon PNG baharu, halaman kad
# (bukan scroll) dan halaman kad resipi Smelter.
#
# Bahagian:
#   A : kad Upgrade dan kawalan halaman (5 kad, 4 setiap halaman, tiada scroll)
#       serta header kapal (ikon + nama Mining Ship) di atas kad pertama
#   B : ikon PNG 128x128 lutsinar dipakai dalam kad dan popup; ikon kad
#       Reinforced Drill ialah ikon drill merah; popup pejal dan semua kad
#       tersembunyi semasa popup dibuka (hanya header kapal kelihatan)
#   C : beli Level 1 setiap upgrade, kos naik ikut level, butang "Upgrade",
#       mati bila bahan kurang dan bila Level 10
#   D : kesan sebenar pada Level 1, 5 dan 10 (tenaga, HP, hasil, damage)
#   E : keluar/masuk kilang, simpanan kekal, musnah hilangkan semua upgrade
#   F : Smelter guna halaman (bukan scroll), 10 kotak output dan panel kekal

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const LEBAN := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const STEEL := preload("res://scene/Item/0009Steel/Steel.tscn")
const UL := preload("res://scene/level_3/build_system/Spaceship/UpgradeLombong.gd")

const NAMA := ["Reinforced Drill", "Efficient Energy", "Reinforced Hull", "Harvest Module", "Power Drill"]
const ID := ["gerudi", "efisien_tenaga", "reinforced_hull", "harvest_module", "power_drill"]
const IKON := [
	"res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png",
	"res://scene/level_3/build_system/icons/upgrade_efficient_energy.png",
	"res://scene/level_3/build_system/icons/upgrade_reinforced_hull.png",
	"res://scene/level_3/build_system/icons/upgrade_harvest_module.png",
	"res://scene/level_3/build_system/icons/upgrade_power_drill.png",
]
const IKON_4_BAHARU := [
	"res://scene/level_3/build_system/icons/upgrade_efficient_energy.png",
	"res://scene/level_3/build_system/icons/upgrade_reinforced_hull.png",
	"res://scene/level_3/build_system/icons/upgrade_harvest_module.png",
	"res://scene/level_3/build_system/icons/upgrade_power_drill.png",
]
# Kos Level 1 dan Level 2 (Steel, Raw Silica, Meteorite Ice).
const KOS_L1 := [[10, 6, 2], [8, 8, 2], [12, 4, 3], [10, 8, 4], [12, 10, 4]]
const KOS_L2 := [[15, 9, 3], [12, 12, 3], [18, 6, 5], [15, 12, 6], [18, 15, 6]]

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


func _tekan_tab(kilang: Node, indeks: int) -> void:
	var butang: Array = kilang.get("_butang_tab")
	(butang[indeks] as Button).pressed.emit()


func _klik_kad(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)


func _cari_nod(nod: Node, nama: String) -> Node:
	if nod.name == nama:
		return nod
	for anak in nod.get_children():
		var hasil: Node = _cari_nod(anak, nama)
		if hasil != null:
			return hasil
	return null


func _ada_scroll(nod: Node) -> bool:
	if nod is ScrollContainer:
		return true
	for anak in nod.get_children():
		if _ada_scroll(anak):
			return true
	return false


func _ada_nod_kotak(nod: Node) -> bool:
	for anak in nod.get_children():
		if anak is PanelContainer or anak is Panel:
			return true
		if _ada_nod_kotak(anak):
			return true
	return false


func _jumlah_simpanan(kapal: Node) -> int:
	var jumlah: int = 0
	for entri in kapal.get("simpanan"):
		jumlah += int(entri.get("kuantiti", 0))
	return jumlah


func _buat_stub_drop() -> Node2D:
	var stub := Node2D.new()
	var dc := DropComponent.new()
	dc.name = "DropComponent"
	dc.drop_scenes = [STEEL]
	dc.drop_percentages = [100.0]
	stub.add_child(dc)
	add_child(stub)
	return stub


func _buat_husk(pos: Vector2, max_hp: int) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", max_hp)
	add_child(husk)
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
	return husk


func _buat_lebah(pos: Vector2, max_hp: int) -> Node2D:
	var lebah: Node2D = LEBAN.instantiate()
	add_child(lebah)
	lebah.global_position = pos
	lebah.set_physics_process(false)
	lebah.set_process(false)
	var hc: Node = lebah.get_node_or_null("HealthComponent")
	if hc != null:
		hc.set("max_hp", max_hp)
		hc.set("hp", max_hp)
	return lebah


func _hp_mob(mob: Node) -> int:
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and "hp" in hc:
		return int(hc.get("hp"))
	if "hp" in mob:
		return int(mob.get("hp"))
	return -1


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _buat_kapal(pos: Vector2) -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = pos
	kapal.set_physics_process(false)
	kapal.set_process(false)
	return kapal


func _naik_ke(kapal: Node2D, id: String, target: int) -> void:
	while int(kapal.call("level_upgrade", id)) < target \
			and int(kapal.call("level_upgrade", id)) < UL.level_maks(id):
		kapal.call("naik_level_upgrade", id)


func _peta_kos(kad: Dictionary) -> Dictionary:
	var peta: Dictionary = {}
	for baris in kad["bahan"]:
		var label: Label = baris["label"]
		if label == null or not (baris["baris"] as Control).visible:
			continue
		var keping: PackedStringArray = label.text.split("/")
		if keping.size() == 2:
			peta[str(baris["nama"])] = int(keping[1])
	return peta


func _peta_dari_tiga(tiga: Array) -> Dictionary:
	return {"Steel": int(tiga[0]), "Raw Silica": int(tiga[1]), "Meteorite Ice": int(tiga[2])}


func _pergi_halaman(kilang: Node, target: int) -> void:
	var sebelum: Button = kilang.get("_butang_halaman_upgrade_sebelum")
	var seterusnya: Button = kilang.get("_butang_halaman_upgrade_seterusnya")
	if sebelum != null:
		for _i in 6:
			if sebelum.disabled:
				break
			sebelum.pressed.emit()
	if seterusnya != null:
		for _i in target:
			if seterusnya.disabled:
				break
			seterusnya.pressed.emit()


func _papar_kad(kilang: Node, indeks: int) -> PanelContainer:
	_pergi_halaman(kilang, int(indeks / 4))
	var kad: Dictionary = kilang.get("_kad_upgrade_senarai")[indeks]
	return kad["panel"]


func _jalan() -> void:
	_set_bahan(0, 0, 0)
	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	kilang.call("_buka_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	var kad_list: Array = kilang.get("_kad_upgrade_senarai")
	var butang: Button = kilang.get("_butang_craft")
	var menu_u: PanelContainer = kilang.get("_menu")
	var label_hal: Label = kilang.get("_label_halaman_upgrade")
	var btn_prev: Button = kilang.get("_butang_halaman_upgrade_sebelum")
	var btn_next: Button = kilang.get("_butang_halaman_upgrade_seterusnya")
	var popup_sah: Control = kilang.get("_popup_pengesahan")
	var btn_sah: Button = kilang.get("_butang_sah_pengesahan")
	var btn_batal: Button = kilang.get("_butang_batal_pengesahan")
	var inv: Node = get_node("/root/InventoryManager")
	_tekan_tab(kilang, 2)
	await get_tree().process_frame
	await get_tree().process_frame

	# --- A1: tiada ScrollContainer di seluruh kilang; tanpa kapal tiada kad ---
	var tiada_scroll: bool = not _ada_scroll(kilang) and not _ada_scroll(menu_u)
	var semua_tersembunyi: bool = kad_list.size() == 5
	for kad in kad_list:
		if (kad["panel"] as Control).visible:
			semua_tersembunyi = false
	butang.pressed.emit()
	await get_tree().process_frame
	_semak(tiada_scroll and semua_tersembunyi and butang.disabled \
		and popup_sah != null and not popup_sah.visible,
		"a1: tiada ScrollContainer; tanpa Mining Ship -> 5 kad tersembunyi, butang mati dan tiada popup")

	# --- A2: dengan Mining Ship -> 5 kad dalam 2 halaman (4 + 1 kad) ---
	var kapal: Node2D = _buat_kapal(kilang.global_position)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	var nama_betul: bool = true
	for i in kad_list.size():
		var label_nama: Label = kad_list[i]["nama"]
		if label_nama == null or label_nama.text != NAMA[i]:
			nama_betul = false
	_semak(kad_list.size() == 5 and nama_betul and not _ada_scroll(kilang),
		"a2: 5 kad upgrade wujud, nama betul, masih tiada ScrollContainer")
	var hal_ok: bool = label_hal != null and label_hal.text == "1/2" \
		and btn_prev != null and btn_prev.disabled \
		and btn_next != null and not btn_next.disabled
	for i in 4:
		if not (kad_list[i]["panel"] as Control).visible:
			hal_ok = false
	if (kad_list[4]["panel"] as Control).visible:
		hal_ok = false
	_semak(hal_ok, "a3: halaman 1/2 papar kad 1-4 sahaja, kawalan < > ada di tengah")
	var r_menu: Rect2 = menu_u.get_global_rect()
	var r_sebelum: Rect2 = Rect2()
	var kad_4_ok: bool = true
	for i in 4:
		var rk: Rect2 = (kad_list[i]["panel"] as Control).get_global_rect()
		if absf(rk.size.y - 68.0) > 0.01 or rk.position.y < r_menu.position.y - 0.01 \
				or rk.end.y > r_menu.end.y + 0.01:
			kad_4_ok = false
		if i > 0 and r_sebelum.end.y > rk.position.y + 0.01:
			kad_4_ok = false
		r_sebelum = rk
	_semak(menu_u.size.is_equal_approx(Vector2(264.0, 472.0)) and kad_4_ok,
		"a4: 4 kad dalam halaman tidak terpotong dan tiada bertindih (panel %.0f x %.0f)"
		% [menu_u.size.x, menu_u.size.y])
	var nav_u: HBoxContainer = kilang.get("_kawalan_halaman_upgrade")
	var r_nav: Rect2 = nav_u.get_global_rect()
	var r_btn: Rect2 = butang.get_global_rect()
	var tengah_nav: float = r_nav.position.x + r_nav.size.x * 0.5
	var tengah_menu: float = r_menu.position.x + r_menu.size.x * 0.5
	_semak(nav_u.visible and nav_u.get_parent() == butang.get_parent() \
		and nav_u.get_index() + 1 == butang.get_index() \
		and r_nav.end.y <= r_btn.position.y + 0.01 \
		and r_btn.position.y - r_nav.end.y <= 8.0 \
		and absf(tengah_nav - tengah_menu) <= 1.0,
		"a4b: baris halaman di tengah TEPAT di atas butang Upgrade (nav bawah %.1f <= butang atas %.1f)"
		% [r_nav.end.y, r_btn.position.y])
	btn_next.pressed.emit()
	await get_tree().process_frame
	var r4: Rect2 = (kad_list[4]["panel"] as Control).get_global_rect()
	var hal2: bool = label_hal.text == "2/2" and (kad_list[4]["panel"] as Control).visible \
		and not btn_prev.disabled and btn_next.disabled \
		and r4.end.y <= r_menu.end.y + 0.01
	for i in 4:
		if (kad_list[i]["panel"] as Control).visible:
			hal2 = false
	_semak(hal2, "a5: halaman 2/2 papar kad 5 sahaja, anak panah seterusnya mati")
	btn_prev.pressed.emit()
	await get_tree().process_frame
	_semak(label_hal.text == "1/2" and (kad_list[0]["panel"] as Control).visible \
		and (kad_list[3]["panel"] as Control).visible \
		and not (kad_list[4]["panel"] as Control).visible,
		"a6: anak panah < kembali ke halaman 1/2 dengan kad 1-4")

	# --- A7: header kapal di atas kad 1; susun atur kekal dalam panel ---
	var kepala: HBoxContainer = kilang.get("_kepala_upgrade")
	var ikon_kepala: TextureRect = _cari_nod(kilang, "IkonKapalUpgrade") as TextureRect
	var nama_kepala: Label = _cari_nod(kilang, "NamaKapalUpgrade") as Label
	var r_kepala: Rect2 = kepala.get_global_rect() if kepala != null else Rect2()
	var r_kad1: Rect2 = (kad_list[0]["panel"] as Control).get_global_rect()
	var r_kad4: Rect2 = (kad_list[3]["panel"] as Control).get_global_rect()
	var r_nav2: Rect2 = nav_u.get_global_rect()
	var r_btn2: Rect2 = butang.get_global_rect()
	var kepala_ok: bool = kepala != null and kepala.visible \
		and ikon_kepala != null and ikon_kepala.texture != null \
		and ikon_kepala.texture.resource_path.contains("mining_ship.png") \
		and nama_kepala != null and nama_kepala.text == "Mining Ship" \
		and r_kepala.position.y >= r_menu.position.y - 0.01 \
		and r_kepala.end.y <= r_kad1.position.y + 0.01 \
		and absf((r_kepala.position.x + r_kepala.size.x * 0.5) \
			- (r_menu.position.x + r_menu.size.x * 0.5)) <= 1.0
	_semak(kepala_ok,
		"a7: header kapal (ikon Mining Ship + nama 'Mining Ship') di tengah atas kad 1")
	var susun_ok: bool = r_kad1.position.y >= r_kepala.end.y - 0.01 \
		and r_kad4.end.y <= r_nav2.position.y + 0.01 \
		and r_nav2.end.y <= r_btn2.position.y + 0.01 \
		and r_btn2.end.y <= r_menu.end.y + 0.01 \
		and r_btn2.position.y - r_nav2.end.y <= 8.0
	for i in 4:
		var rk2: Rect2 = (kad_list[i]["panel"] as Control).get_global_rect()
		if rk2.position.y < r_menu.position.y - 0.01 or rk2.end.y > r_menu.end.y + 0.01:
			susun_ok = false
		if i < 3:
			var rk_next: Rect2 = (kad_list[i + 1]["panel"] as Control).get_global_rect()
			if rk2.end.y > rk_next.position.y + 0.01:
				susun_ok = false
	_semak(susun_ok,
		"a7b: kad, baris halaman dan butang Upgrade kekal dalam panel; kad tidak bertindih baris halaman")

	# --- B1: PNG 128x128 latar lutsinar ---
	var png_ok: bool = true
	for laluan in IKON_4_BAHARU:
		if not ResourceLoader.exists(laluan):
			png_ok = false
			continue
		var tex: Texture2D = load(laluan)
		var img: Image = tex.get_image()
		if img == null:
			png_ok = false
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_width() != 128 or img.get_height() != 128:
			png_ok = false
		for p in [Vector2i(0, 0), Vector2i(127, 0), Vector2i(0, 127), Vector2i(127, 127)]:
			if img.get_pixelv(p).a > 0.001:
				png_ok = false
		var ada_lutsinar: bool = false
		var ada_legap: bool = false
		for y in range(0, 128, 4):
			for x in range(0, 128, 4):
				var a: float = img.get_pixel(x, y).a
				if a <= 0.001:
					ada_lutsinar = true
				elif a >= 0.99:
					ada_legap = true
		if not ada_lutsinar or not ada_legap:
			png_ok = false
	_semak(png_ok, "b1: 4 PNG baharu 128x128 dengan latar lutsinar (sudut alpha 0)")

	# --- B2: popup setiap upgrade: tajuk, ikon, teks, level semasa/seterusnya,
	# latar pejal tanpa border, Close ---
	for i in 5:
		var panel: PanelContainer = _papar_kad(kilang, i)
		await get_tree().process_frame
		_klik_kad(panel)
		await get_tree().process_frame
		_klik_kad(panel)
		await get_tree().process_frame
		await get_tree().process_frame
		var popup: Control = kilang.get("_popup_upgrade")
		var tajuk: Label = _cari_nod(popup, "TajukPopup") as Label
		var ikon: TextureRect = _cari_nod(popup, "IkonUpgrade") as TextureRect
		var teks: Label = _cari_nod(popup, "TeksPenerangan") as Label
		var teks_level: Label = _cari_nod(popup, "TeksLevelPopup") as Label
		var latar: ColorRect = _cari_nod(popup, "LatarPopup") as ColorRect
		var tutup: Button = _cari_nod(popup, "ButangTutupPopup") as Button
		var r_popup: Rect2 = popup.get_global_rect()
		var r_latar: Rect2 = latar.get_global_rect() if latar != null else Rect2()
		var kad_semua_tersembunyi: bool = true
		for kad_t in kad_list:
			if (kad_t["panel"] as Control).visible:
				kad_semua_tersembunyi = false
		var kepala_kekal: bool = kepala != null and kepala.visible
		var popup_ok: bool = popup.visible and tajuk != null and tajuk.text == NAMA[i] \
			and ikon != null and ikon.texture != null \
			and ikon.texture.resource_path == IKON[i] \
			and teks != null and teks.text.length() > 20 \
			and teks_level != null and teks_level.text.contains("Current") \
			and teks_level.text.contains("Next (Lv 1/%d)" % UL.level_maks(ID[i])) \
			and not (popup is PanelContainer) and not (popup is Panel) \
			and not _ada_nod_kotak(popup) and not popup.has_theme_stylebox_override("panel") \
			and latar != null and latar.color.a >= 0.999 \
			and r_latar.size.x >= r_popup.size.x - 0.01 \
			and r_latar.size.y >= r_popup.size.y - 0.01 \
			and latar.get_parent().get_child(0) == latar \
			and tutup != null and tutup.text == "Close" \
			and kad_semua_tersembunyi and kepala_kekal
		_semak(popup_ok,
			"b2%d: popup %s ada tajuk, ikon PNG, teks, level, latar pejal; semua kad tersembunyi, hanya header kapal kelihatan"
			% [i + 1, NAMA[i]])
		if tutup != null:
			tutup.pressed.emit()
			await get_tree().process_frame
		var kad_pulih: bool = true
		var hal_kini: int = int(kilang.get("_halaman_upgrade"))
		for j in 5:
			if (kad_list[j]["panel"] as Control).visible != (int(j / 4) == hal_kini):
				kad_pulih = false
		_semak(not popup.visible and menu_u.visible and kad_pulih \
				and kepala != null and kepala.visible,
			"b3%d: Close menutup popup %s dan kad halaman semasa kembali kelihatan"
			% [i + 1, NAMA[i]])

	# Ikon kad: Reinforced Drill guna ikon drill merah; 4 upgrade lain guna PNG
	# baharu masing-masing.
	var kad_ikon_ok: bool = true
	for i in 5:
		var panel: PanelContainer = _papar_kad(kilang, i)
		await get_tree().process_frame
		var ikon_kad: TextureRect = kad_list[i]["ikon"]
		if ikon_kad.texture == null or ikon_kad.texture.resource_path != IKON[i]:
			kad_ikon_ok = false
		elif i == 0:
			var img_g: Image = ikon_kad.texture.get_image()
			if img_g == null:
				kad_ikon_ok = false
			else:
				if img_g.is_compressed():
					img_g.decompress()
				img_g.convert(Image.FORMAT_RGBA8)
				var merah: int = 0
				var jumlah: int = 0
				for gy in range(0, img_g.get_height(), 2):
					for gx in range(0, img_g.get_width(), 2):
						var c: Color = img_g.get_pixel(gx, gy)
						if c.a > 0.5:
							jumlah += 1
							if c.r > 0.25 and c.r > c.g + 0.08 and c.r > c.b + 0.08:
								merah += 1
				if jumlah == 0 or float(merah) / float(jumlah) < 0.6:
					kad_ikon_ok = false
		if not panel.visible:
			kad_ikon_ok = false
	_semak(kad_ikon_ok,
		"b4: ikon kad Reinforced Drill ialah ikon drill merah; 4 upgrade lain guna PNG baharu")

	# --- C: kos naik ikut level (fungsi bersama) ---
	var kos_naik_ok: bool = true
	for id in ID:
		var sebelum: Dictionary = {}
		for lvl in range(1, 11):
			var kos: Array = UL.kos_level(id, lvl)
			for baris in kos:
				var nama_b: String = str(baris["nama"])
				var perlu: int = int(baris["diperlukan"])
				if lvl > 1 and perlu <= int(sebelum.get(nama_b, 0)):
					kos_naik_ok = false
				sebelum[nama_b] = perlu
		if not (UL.kos_untuk_naik(id, 10) as Array).is_empty():
			kos_naik_ok = false
	_semak(kos_naik_ok, "c1: kos bahan setiap upgrade naik ikut level 1 -> 10; Level 10 tiada kos lagi")

	# --- C2: beli Level 1 setiap upgrade melalui kad + butang Upgrade + popup pengesahan ---
	for i in 5:
		var kad: Dictionary = kad_list[i]
		var panel: PanelContainer = _papar_kad(kilang, i)
		await get_tree().process_frame
		_klik_kad(panel)
		await get_tree().process_frame
		(kilang.get("_butang_tutup_popup") as Button).pressed.emit()
		await get_tree().process_frame
		var label_level: Label = kad["level"]
		var status: Label = kad["status"]
		var maks_i: int = UL.level_maks(ID[i])
		_semak(label_level != null and label_level.text == "Lv 0/%d" % maks_i,
			"c2%d: kad %s tunjuk Lv 0/%d sebelum dibeli" % [i + 1, NAMA[i], maks_i])
		_set_bahan(KOS_L1[i][0], KOS_L1[i][1], KOS_L1[i][2])
		kilang.call("_segarkan_menu")
		await get_tree().process_frame
		var peta1: Dictionary = _peta_kos(kad)
		_semak(peta1 == _peta_dari_tiga(KOS_L1[i]) and status.text == "Ready" \
			and not butang.disabled and butang.text == "Upgrade",
			"c3%d: %s Level 1 -> kos betul, status Ready, butang Upgrade aktif" % [i + 1, NAMA[i]])
		butang.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var p_tajuk: Label = _cari_nod(popup_sah, "TajukPengesahan") as Label
		var p_level: Label = _cari_nod(popup_sah, "LevelPengesahan") as Label
		var p_kos: Label = _cari_nod(popup_sah, "KosPengesahan") as Label
		var p_latar: ColorRect = _cari_nod(popup_sah, "LatarPopupPengesahan") as ColorRect
		var sah_teks: String = "Lv 0/%d \u2192 Lv 1/%d" % [maks_i, maks_i]
		var kos_teks_ok: bool = p_kos != null \
			and p_kos.text.contains("Materials to deduct") \
			and p_kos.text.contains("Steel x %d" % KOS_L1[i][0]) \
			and p_kos.text.contains("Raw Silica x %d" % KOS_L1[i][1]) \
			and p_kos.text.contains("Meteorite Ice x %d" % KOS_L1[i][2])
		var kad_sah_tersembunyi: bool = true
		for kad_t in kad_list:
			if (kad_t["panel"] as Control).visible:
				kad_sah_tersembunyi = false
		var popup_ok: bool = popup_sah != null and popup_sah.visible \
			and p_tajuk != null and p_tajuk.text == NAMA[i] \
			and p_level != null and p_level.text == sah_teks \
			and kos_teks_ok \
			and not (popup_sah is PanelContainer) and not (popup_sah is Panel) \
			and not _ada_nod_kotak(popup_sah) \
			and p_latar != null and p_latar.color.a >= 0.999 \
			and btn_sah != null and btn_sah.text == "Upgrade" \
			and btn_batal != null and btn_batal.text == "Cancel" \
			and int(kapal.call("level_upgrade", ID[i])) == 0 \
			and inv.bilangan_item("item_0009") == KOS_L1[i][0] \
			and inv.bilangan_item("item_0003") == KOS_L1[i][1] \
			and inv.bilangan_item("item_0002") == KOS_L1[i][2] \
			and kad_sah_tersembunyi and kepala != null and kepala.visible
		_semak(popup_ok,
			"c3b%d: tekan Upgrade -> popup pengesahan %s, %s, kos betul, semua kad tersembunyi, belum tolak bahan"
			% [i + 1, NAMA[i], sah_teks])
		if i == 0:
			# Cancel: tiada bahan ditolak dan level kekal.
			btn_batal.pressed.emit()
			await get_tree().process_frame
			_semak(not popup_sah.visible \
				and int(kapal.call("level_upgrade", ID[i])) == 0 \
				and inv.bilangan_item("item_0009") == KOS_L1[i][0] \
				and inv.bilangan_item("item_0003") == KOS_L1[i][1] \
				and inv.bilangan_item("item_0002") == KOS_L1[i][2] \
				and (kad_list[i]["panel"] as Control).visible and kepala.visible,
				"c3c: Cancel -> popup tutup, kad kembali kelihatan, bahan tidak ditolak dan level kekal 0")
			butang.pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
		_semak(popup_sah.visible, "c3d%d: popup pengesahan boleh dibuka semula" % [i + 1])
		btn_sah.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		var status_jangka: String = "Max Level" if i == 0 else "Upgraded"
		_semak(int(kapal.call("level_upgrade", ID[i])) == 1 and label_level.text == "Lv 1/%d" % maks_i \
			and status.text == status_jangka and butang.disabled and not popup_sah.visible \
			and inv.bilangan_item("item_0009") == 0 \
			and (kad_list[i]["panel"] as Control).visible and kepala.visible,
			"c4%d: sahkan Upgrade %s -> bahan ditolak, Level 1 (Lv 1/%d), status %s, butang mati"
			% [i + 1, NAMA[i], maks_i, status_jangka])
		# Kos Level 2 mesti lebih tinggi dan sepadan dengan jadual (kecuali
		# Reinforced Drill yang hanya sekali).
		_set_bahan(999, 999, 999)
		kilang.call("_segarkan_menu")
		await get_tree().process_frame
		var peta2: Dictionary = _peta_kos(kad)
		if i == 0:
			_semak(peta2.is_empty() and status.text == "Max Level" and butang.disabled \
				and butang.text == "Upgrade",
				"c5%d: Reinforced Drill Lv 1/1 -> tiada kos lagi, status Max Level, butang mati" % [i + 1])
			butang.pressed.emit()
			await get_tree().process_frame
			kapal.call("naik_level_upgrade", "gerudi")
			kapal.call("naik_level_upgrade", "gerudi")
			_semak(int(kapal.call("level_upgrade", "gerudi")) == 1 and label_level.text == "Lv 1/1" \
				and inv.bilangan_item("item_0009") == 999 and not popup_sah.visible,
				"c6: cubaan upgrade Reinforced Drill lagi ditolak tanpa tolak bahan atau ubah level")
		else:
			var kos2_ok: bool = peta2 == _peta_dari_tiga(KOS_L2[i])
			for nama_b in peta2.keys():
				if int(peta2[nama_b]) <= int(KOS_L1[i][["Steel", "Raw Silica", "Meteorite Ice"].find(nama_b)]):
					kos2_ok = false
			_semak(kos2_ok and status.text == "Ready" and not butang.disabled \
				and butang.text == "Upgrade",
				"c5%d: selepas Level 1, %s papar kos Level 2 yang lebih tinggi dan butang Upgrade aktif"
				% [i + 1, NAMA[i]])
		_set_bahan(0, 0, 0)
		kilang.call("_segarkan_menu")
		await get_tree().process_frame

	# --- D: kesan sebenar Level 1, 5 dan 10 pada kapal ujian ---
	var uji: Node2D = _buat_kapal(Vector2(3000.0, 0.0))
	await get_tree().process_frame
	_semak(absf(float(uji.call("_kos_tenaga_gerak")) - 2.5) <= 0.001 \
		and absf(float(uji.get("hp_maks")) - 50.0) <= 0.01 \
		and int(uji.call("_kerosakan_mob_berkesan")) == 3,
		"d0: tanpa upgrade -> tenaga 2.5/s, HP maksimum 50, damage asas 3")

	# Efficient Energy: Lv1 2.0/s, Lv5 1.5/s, Lv10 0.875/s.
	_naik_ke(uji, "efisien_tenaga", 1)
	var e1: float = float(uji.call("_kos_tenaga_gerak"))
	_naik_ke(uji, "efisien_tenaga", 5)
	var e5: float = float(uji.call("_kos_tenaga_gerak"))
	_naik_ke(uji, "efisien_tenaga", 10)
	var e10: float = float(uji.call("_kos_tenaga_gerak"))
	_semak(absf(e1 - 2.0) <= 0.001 and absf(e5 - 1.5) <= 0.001 and absf(e10 - 0.875) <= 0.001,
		"d1: Efficient Energy Lv1=%.3f, Lv5=%.3f, Lv10=%.3f tenaga/s" % [e1, e5, e10])

	# Reinforced Hull: Lv1 75, Lv5 175, Lv10 300 HP maksimum dan HP penuh.
	_naik_ke(uji, "reinforced_hull", 1)
	var h1: float = float(uji.get("hp_maks"))
	_naik_ke(uji, "reinforced_hull", 5)
	var h5: float = float(uji.get("hp_maks"))
	_naik_ke(uji, "reinforced_hull", 10)
	var h10: float = float(uji.get("hp_maks"))
	var hp_penuh: bool = absf(float(uji.get("hp")) - h10) <= 0.01
	var label_hp: Label = uji.get("_label_hp")
	_semak(absf(h1 - 75.0) <= 0.01 and absf(h5 - 175.0) <= 0.01 \
		and absf(h10 - 300.0) <= 0.01 and hp_penuh \
		and label_hp != null and label_hp.text == "300/300",
		"d2: Reinforced Hull Lv1=%.0f, Lv5=%.0f, Lv10=%.0f HP maksimum (HUD %s)"
		% [h1, h5, h10, label_hp.text if label_hp != null else "tiada"])

	# Harvest Module: Lv1 4 ketukan=5 drop, Lv10 4 ketukan=14 drop.
	var uji_hasil: Node2D = _buat_kapal(Vector2(3000.0, 0.0))
	await get_tree().process_frame
	var stub := _buat_stub_drop()
	for _k in 4:
		uji_hasil.call("_beri_hasil", stub)
	var tanpa_h: int = _jumlah_simpanan(uji_hasil)
	(uji_hasil.get("simpanan") as Array).clear()
	_naik_ke(uji_hasil, "harvest_module", 1)
	for _k in 4:
		uji_hasil.call("_beri_hasil", stub)
	var h_lv1: int = _jumlah_simpanan(uji_hasil)
	(uji_hasil.get("simpanan") as Array).clear()
	_naik_ke(uji_hasil, "harvest_module", 5)
	uji_hasil.set("_hasil_terkumpul", 0.0)
	for _k in 4:
		uji_hasil.call("_beri_hasil", stub)
	var h_lv5: int = _jumlah_simpanan(uji_hasil)
	(uji_hasil.get("simpanan") as Array).clear()
	_naik_ke(uji_hasil, "harvest_module", 10)
	uji_hasil.set("_hasil_terkumpul", 0.0)
	for _k in 4:
		uji_hasil.call("_beri_hasil", stub)
	var h_lv10: int = _jumlah_simpanan(uji_hasil)
	_semak(tanpa_h == 4 and h_lv1 == 5 and h_lv5 == 9 and h_lv10 == 14,
		"d3: Harvest Module 4 ketukan -> tanpa=%d, Lv1=%d, Lv5=%d, Lv10=%d drop"
		% [tanpa_h, h_lv1, h_lv5, h_lv10])

	# Damage gerudi: Lv1 gerudi=3, Lv1 power=5, Power Lv5=13, Power Lv10=23;
	# level gerudi kekal 1 walaupun diminta naik lebih.
	_naik_ke(uji, "gerudi", 1)
	uji.call("naik_level_upgrade", "gerudi") # pastikan tidak melebihi; uji hanya level
	var uji_dmg: Node2D = _buat_kapal(Vector2(3500.0, 0.0))
	await get_tree().process_frame
	_naik_ke(uji_dmg, "gerudi", 1)
	var dm1: int = int(uji_dmg.call("_kerosakan_mob_berkesan"))
	_naik_ke(uji_dmg, "power_drill", 1)
	var dm_p1: int = int(uji_dmg.call("_kerosakan_mob_berkesan"))
	_naik_ke(uji_dmg, "gerudi", 5)
	_naik_ke(uji_dmg, "power_drill", 5)
	var dm5: int = int(uji_dmg.call("_kerosakan_mob_berkesan"))
	_naik_ke(uji_dmg, "gerudi", 10)
	_naik_ke(uji_dmg, "power_drill", 10)
	var dm10: int = int(uji_dmg.call("_kerosakan_mob_berkesan"))
	_semak(dm1 == 3 and dm_p1 == 5 and dm5 == 13 and dm10 == 23 \
			and int(uji_dmg.call("level_upgrade", "gerudi")) == 1,
		"d4: damage gerudi Lv1=%d, Power Lv1=%d, Power Lv5=%d, Power Lv10=%d (gerudi kekal Lv1)"
		% [dm1, dm_p1, dm5, dm10])

	# Damage sebenar pada husk (Lv5+Lv5 tolak 17) dan AOE Level 10 kena semua
	# mob (termasuk lebah neutral) tolak 32.
	var uji_l5: Node2D = _buat_kapal(Vector2(3600.0, 0.0))
	await get_tree().process_frame
	_naik_ke(uji_l5, "gerudi", 5)
	_naik_ke(uji_l5, "power_drill", 5)
	uji_l5.set("_dipandu", true)
	uji_l5.set("_alat_aktif", true)
	uji_l5.set("_sasaran_lombong", null)
	uji_l5.set("_masa_lombong", 0.0)
	var husk5: CharacterBody2D = _buat_husk(uji_l5.global_position + Vector2(0.0, -19.0), 100)
	await get_tree().process_frame
	await get_tree().physics_frame
	_lombong(uji_l5, 0.6)
	var hp5: int = int(husk5.get("hp"))
	husk5.global_position = Vector2(900.0, 900.0)
	uji_l5.set("_sasaran_lombong", null)
	uji_l5.set("_masa_lombong", 0.0)
	await get_tree().process_frame
	_lombong(uji_l5, 0.2)
	uji_dmg.set("_dipandu", true)
	uji_dmg.set("_alat_aktif", true)
	uji_dmg.set("_sasaran_lombong", null)
	uji_dmg.set("_masa_lombong", 0.0)
	var husk_a: CharacterBody2D = _buat_husk(uji_dmg.global_position + Vector2(0.0, -19.0), 100)
	var husk_b: CharacterBody2D = _buat_husk(uji_dmg.global_position + Vector2(20.0, -22.0), 100)
	var lebah: Node2D = _buat_lebah(uji_dmg.global_position + Vector2(-18.0, -24.0), 100)
	await get_tree().process_frame
	await get_tree().physics_frame
	_lombong(uji_dmg, 0.6)
	_semak(hp5 == 87 and int(husk_a.get("hp")) == 77 \
		and int(husk_b.get("hp")) == 77 and _hp_mob(lebah) == 77,
		"d5: husk gerudi+Power Lv5 100->%d; AOE Power Lv10 100->%d/%d dan lebah neutral 100->%d"
		% [hp5, int(husk_a.get("hp")), int(husk_b.get("hp")), _hp_mob(lebah)])
	husk_a.global_position = Vector2(900.0, 900.0)
	husk_b.global_position = Vector2(900.0, 900.0)
	lebah.global_position = Vector2(900.0, 900.0)
	uji_dmg.set("_sasaran_lombong", null)
	uji_dmg.set("_masa_lombong", 0.0)
	await get_tree().process_frame
	_lombong(uji_dmg, 0.2)

	# Objek lombong kekal 1 damage setiap ketukan walaupun Level 10.
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = uji_dmg.global_position + Vector2(0.0, -19.0)
	meteor.set("global_center_position", uji_dmg.global_position + Vector2(0.0, -19.0))
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	var hp_meteor: int = int(meteor.get("hp"))
	await get_tree().process_frame
	_lombong(uji_dmg, 0.6)
	_semak(int(meteor.get("hp")) == hp_meteor - 1,
		"d6: objek lombong kekal 1 damage setiap ketukan pada Level 10 (%d -> %d)"
		% [hp_meteor, int(meteor.get("hp"))])
	meteor.global_position = Vector2(900.0, 900.0)

	# --- E: popup di Level 2 tunjuk kesan semasa dan seterusnya ---
	var panel0: PanelContainer = _papar_kad(kilang, 0)
	await get_tree().process_frame
	_klik_kad(panel0)
	await get_tree().process_frame
	_klik_kad(panel0)
	await get_tree().process_frame
	await get_tree().process_frame
	var popup_e: Control = kilang.get("_popup_upgrade")
	var teks_lvl_e: Label = _cari_nod(popup_e, "TeksLevelPopup") as Label
	_semak(teks_lvl_e != null and teks_lvl_e.text.contains("Current (Lv 1/1)") \
		and teks_lvl_e.text.contains("Next: maximum level reached") \
		and teks_lvl_e.text.contains("damage every 0.5"),
		"e1: popup Reinforced Drill Lv1/1 tunjuk kesan dan maksimum dicapai")
	(kilang.get("_butang_tutup_popup") as Button).pressed.emit()
	await get_tree().process_frame

	# --- E2: keluar/masuk kilang, simpanan kekal, musnah hilangkan upgrade ---
	var level_awal: Dictionary = {}
	for i in 5:
		level_awal[ID[i]] = int(kapal.call("level_upgrade", ID[i]))
	kapal.global_position = kilang.global_position + Vector2(300.0, 0.0)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	var kad_hilang: bool = not (kilang.get("_bekas_upgrade") as Control).visible
	for kad in kad_list:
		if (kad["panel"] as Control).visible:
			kad_hilang = false
	var level_kekal: bool = true
	for i in 5:
		if int(kapal.call("level_upgrade", ID[i])) != int(level_awal[ID[i]]):
			level_kekal = false
	_semak(kad_hilang and level_kekal and butang.disabled,
		"e2: kapal keluar kilang -> kad tersembunyi, semua level upgrade kekal pada kapal")
	kapal.global_position = kilang.global_position
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	_semak((kilang.get("_bekas_upgrade") as Control).visible \
		and (kad_list[0]["level"] as Label).text == "Lv 1/1" \
		and (kad_list[1]["level"] as Label).text == "Lv 1/10",
		"e3: kapal masuk semula -> kad Upgrade kembali dengan level Lv 1/1 dan Lv 1/10")

	var data_simpan: Dictionary = kapal.get_node("SaveComponent").get_data()
	var simpan_level_ok: bool = true
	for i in 5:
		if data_simpan.get("level_upgrade_" + ID[i], -1) != level_awal[ID[i]]:
			simpan_level_ok = false
	_semak(simpan_level_ok, "e4: data simpanan menyimpan level upgrade setiap upgrade (%s)" % str(level_awal))
	var kapal_simpan: Node2D = _buat_kapal(Vector2(4000.0, 0.0))
	await get_tree().process_frame
	kapal_simpan.call("pakai_data_simpanan_tambahan", data_simpan)
	await get_tree().process_frame
	var dimuat_ok: bool = true
	for i in 5:
		if int(kapal_simpan.call("level_upgrade", ID[i])) != int(level_awal[ID[i]]):
			dimuat_ok = false
	_semak(dimuat_ok and absf(float(kapal_simpan.get("hp_maks")) - 75.0) <= 0.01 \
		and absf(float(kapal_simpan.call("_kos_tenaga_gerak")) - 2.0) <= 0.001 \
		and int(kapal_simpan.call("_kerosakan_mob_berkesan")) == 5,
		"e5: kapal dimuat semula kekal level dan kesan (HP 75, tenaga 2.0, damage 5)")
	kapal_simpan.call("take_damage", 999.0)
	await get_tree().process_frame
	var hilang_semua: bool = true
	for i in 5:
		if int(kapal_simpan.call("level_upgrade", ID[i])) != 0:
			hilang_semua = false
	_semak(hilang_semua and absf(float(kapal_simpan.get("hp_maks")) - 50.0) <= 0.01 \
		and absf(float(kapal_simpan.call("_kos_tenaga_gerak")) - 2.5) <= 0.001 \
		and int(kapal_simpan.call("_kerosakan_mob_berkesan")) == 3,
		"e6: kapal musnah -> semua level upgrade hilang (HP 50, tenaga 2.5, damage 3)")

	# --- E7: Level 10 -> kad tunjuk Lv 10/10, status Max Level, butang mati ---
	_naik_ke(kapal, "gerudi", 10)
	panel0 = _papar_kad(kilang, 0)
	await get_tree().process_frame
	_klik_kad(panel0)
	await get_tree().process_frame
	(kilang.get("_butang_tutup_popup") as Button).pressed.emit()
	await get_tree().process_frame
	_set_bahan(999, 999, 999)
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	var kad0: Dictionary = kad_list[0]
	var kos_tersembunyi: bool = true
	for baris in kad0["bahan"]:
		if (baris["baris"] as Control).visible:
			kos_tersembunyi = false
	butang.pressed.emit()
	await get_tree().process_frame
	_semak((kad0["level"] as Label).text == "Lv 1/1" \
		and (kad0["status"] as Label).text == "Max Level" \
		and butang.disabled and butang.text == "Upgrade" and kos_tersembunyi \
		and not popup_sah.visible,
		"e7: Reinforced Drill Lv1/1 -> kad Lv 1/1, status Max Level, tiada kos lagi, butang mati dan tiada popup")
	_klik_kad(panel0)
	await get_tree().process_frame
	_klik_kad(panel0)
	await get_tree().process_frame
	await get_tree().process_frame
	var teks_lvl_max: Label = _cari_nod(kilang.get("_popup_upgrade"), "TeksLevelPopup") as Label
	_semak(teks_lvl_max != null and teks_lvl_max.text.contains("Current (Lv 1/1)") \
		and teks_lvl_max.text.contains("Next: maximum level reached"),
		"e8: popup Reinforced Drill tunjuk kesan Lv 1/1 dan maksimum dicapai")
	(kilang.get("_butang_tutup_popup") as Button).pressed.emit()
	await get_tree().process_frame

	# --- F: Smelter guna halaman (bukan scroll), 10 kotak output, panel sama ---
	var smelter: Node2D = SMELTER.instantiate()
	add_child(smelter)
	smelter.global_position = Vector2(-800.0, 0.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	var menu_s: PanelContainer = smelter.get("menu_ui")
	if menu_s != null:
		menu_s.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	var kad_s: Array = smelter.get("kad_ui")
	var label_s: Label = smelter.get("_label_halaman")
	var btn_prev_s: Button = smelter.get("_butang_sebelum")
	var btn_next_s: Button = smelter.get("_butang_seterusnya")
	var slot_s: Array = smelter.get("_hasil_slot")
	var r_menu_s: Rect2 = menu_s.get_global_rect() if menu_s != null else Rect2()
	var semua_kad_s: bool = kad_s.size() == 4
	for kad in kad_s:
		var ps: Control = kad["panel"]
		if ps == null or not ps.visible:
			semua_kad_s = false
		else:
			var rs: Rect2 = ps.get_global_rect()
			if rs.position.y < r_menu_s.position.y - 0.01 or rs.end.y > r_menu_s.end.y + 0.01:
				semua_kad_s = false
	var kawalan_ok: bool = true
	if kad_s.size() > 0:
		for kunci in ["butang_craft", "butang_kurang", "butang_tambah", "butang_maks"]:
			if kad_s[0].get(kunci) == null:
				kawalan_ok = false
	_semak(not _ada_scroll(smelter) and label_s != null and label_s.text == "1/1" \
		and btn_prev_s != null and btn_next_s != null \
		and menu_s != null and menu_s.size.is_equal_approx(Vector2(264.0, 472.0)),
		"f1: Smelter tiada ScrollContainer, ada kawalan halaman 1/1, panel 264 x 472")
	_semak(semua_kad_s and kawalan_ok and slot_s.size() == 10 \
		and smelter.get("butang_tutup") != null and smelter.get("butang_demolish") != null,
		"f2: 4 kad resipi Smelter muat dalam panel, 10 kotak output, kuantiti/Max/Craft/Close/Demolish kekal")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
