extends Node2D

# Ujian 5 upgrade Mining Ship dalam tab Upgrade Space Factory:
#   - kelima-lima kad (Reinforced Drill, Efficient Energy, Reinforced Hull,
#     Harvest Module, Power Drill) hanya muncul bila Mining Ship dalam kilang
#   - senarai kad boleh ditatal (ScrollContainer)
#   - setiap kad membuka popup dengan tajuk, ikon dan teks; latar pejal tanpa
#     border dan butang Close menutupnya
#   - setiap upgrade boleh dibeli dengan bahan cukup, status "Upgraded" dan
#     butang mati; kekal bila keluar/masuk kilang dan ikut simpanan; hilang
#     bila kapal musnah
#   - kesan: tenaga bergerak kurang 20%, HP maksimum +25 (50 -> 75) dan HP
#     semasa ikut penuh, hasil lombong +25% (5 drop bagi 4 ketukan), damage
#     gerudi kepada mob 3 -> 5; objek lombong kekal 1 damage setiap ketukan

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const STEEL := preload("res://scene/Item/0009Steel/Steel.tscn")

const NAMA := ["Reinforced Drill", "Efficient Energy", "Reinforced Hull", "Harvest Module", "Power Drill"]
const ID := ["gerudi", "efisien_tenaga", "reinforced_hull", "harvest_module", "power_drill"]
const IKON := [
	"res://scene/level_3/build_system/icons/upgrade_reinforced_drill.png",
	"res://assets/ui/ikon_energy.png",
	"res://assets/ui/ikon_hp.png",
	"res://scene/Item/0004Geode/Image_129.png",
	"res://assets/ui/ikon_tembak.png",
]
# Kos setiap upgrade ikut susunan Steel, Raw Silica, Meteorite Ice.
const KOS := [
	[10, 6, 2],
	[8, 8, 2],
	[12, 4, 3],
	[10, 8, 4],
	[12, 10, 4],
]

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
	var kad_senarai: Array = kilang.get("_kad_upgrade_senarai")
	var skrol: ScrollContainer = kilang.get("_skrol_upgrade")
	var butang: Button = kilang.get("_butang_craft")
	_tekan_tab(kilang, 2)
	await get_tree().process_frame
	await get_tree().process_frame

	# Tanpa Mining Ship: kelima-lima kad dan senarai tatal tersembunyi.
	var semua_tersembunyi: bool = kad_senarai.size() == 5 and skrol != null
	for kad in kad_senarai:
		if (kad["panel"] as Control).visible:
			semua_tersembunyi = false
	_semak(semua_tersembunyi and skrol != null and not skrol.visible and butang.disabled,
		"b1: tanpa Mining Ship -> 5 kad Upgrade dan senarai tatal tersembunyi, butang mati")

	# Dengan Mining Ship: kelima-lima kad, nama dan senarai boleh ditatal.
	var kapal: Node2D = _buat_kapal(kilang.global_position)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	var semua_nampak: bool = kad_senarai.size() == 5
	var nama_betul: bool = true
	for i in kad_senarai.size():
		var kad: Dictionary = kad_senarai[i]
		if not (kad["panel"] as Control).visible:
			semua_nampak = false
		var label_nama: Label = kad["nama"]
		if label_nama == null or label_nama.text != NAMA[i]:
			nama_betul = false
	_semak(semua_nampak and skrol.visible and nama_betul,
		"b2: Mining Ship dalam kilang -> 5 kad Upgrade kelihatan dengan nama betul")
	var menu_u: PanelContainer = kilang.get("_menu")
	var r_skrol: Rect2 = skrol.get_global_rect()
	var r_menu: Rect2 = menu_u.get_global_rect()
	var senarai_u: Control = skrol.get_node("SenaraiUpgrade")
	var muat: bool = r_skrol.position.y >= r_menu.position.y - 0.01 \
		and r_skrol.end.y <= r_menu.end.y + 0.01 \
		and senarai_u.size.y >= 5.0 * 68.0 - 1.0
	_semak(skrol.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
		and menu_u.size.is_equal_approx(Vector2(264.0, 472.0)) and muat,
		"b3: senarai 5 kad Upgrade muat dalam panel dan boleh ditatal menegak (skrol %.0f x %.0f, kandungan %.0f, panel %.0f x %.0f)"
		% [skrol.size.x, skrol.size.y, senarai_u.size.y, menu_u.size.x, menu_u.size.y])

	# Semak setiap upgrade: popup, beli, status dan bahan ditolak.
	for i in 5:
		var kad: Dictionary = kad_senarai[i]
		var panel: PanelContainer = kad["panel"]
		var status: Label = kad["status"]
		_klik_kad(panel)
		await get_tree().process_frame
		await get_tree().process_frame
		var popup: Control = kilang.get("_popup_upgrade")
		var tajuk: Label = _cari_nod(popup, "TajukPopup") as Label
		var ikon: TextureRect = _cari_nod(popup, "IkonUpgrade") as TextureRect
		var teks: Label = _cari_nod(popup, "TeksPenerangan") as Label
		var tutup: Button = _cari_nod(popup, "ButangTutupPopup") as Button
		var latar: ColorRect = _cari_nod(popup, "LatarPopup") as ColorRect
		var r_popup: Rect2 = popup.get_global_rect()
		var r_latar: Rect2 = latar.get_global_rect() if latar != null else Rect2()
		var latar_pejal: bool = latar != null and latar.color.a >= 0.999 \
			and r_latar.size.x >= r_popup.size.x - 0.01 \
			and r_latar.size.y >= r_popup.size.y - 0.01 \
			and latar.get_parent().get_child(0) == latar
		var popup_ok: bool = popup.visible and tajuk != null and tajuk.text == NAMA[i] \
			and ikon != null and ikon.texture != null \
			and ikon.texture.resource_path == IKON[i] \
			and teks != null and teks.text.length() > 20 \
			and not (popup is PanelContainer) and not (popup is Panel) \
			and not _ada_nod_kotak(popup) \
			and not popup.has_theme_stylebox_override("panel") and latar_pejal \
			and tutup != null and tutup.text == "Close"
		_semak(popup_ok,
			"b4%d: popup %s buka dengan tajuk, ikon, teks, latar pejal tanpa border dan Close"
			% [i + 1, NAMA[i]])
		if tutup != null:
			tutup.pressed.emit()
			await get_tree().process_frame
		_semak(not popup.visible and kilang.get("_menu").visible,
			"b5%d: Close menutup popup %s dan panel kilang kekal terbuka" % [i + 1, NAMA[i]])

		# Kad yang ditekan menjadi pilihan; bahan cukup -> status Ready & aktif.
		_set_bahan(KOS[i][0], KOS[i][1], KOS[i][2])
		kilang.call("_segarkan_menu")
		await get_tree().process_frame
		_semak(int(kilang.get("_indeks_upgrade")) == i and status.text == "Ready"
			and not butang.disabled,
			"b6%d: kad %s dipilih, status Ready, butang Upgrade aktif" % [i + 1, NAMA[i]])
		var sebelum: Vector2 = kapal.global_position
		# Kesan khas sebelum beli: HP rendah untuk ujian Hull, hasil tanpa modul.
		if i == 2:
			kapal.set("hp", 30.0)
		butang.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		_semak(bool(kapal.call("sudah_upgrade", ID[i])) and status.text == "Upgraded"
			and butang.disabled,
			"b7%d: beli %s berjaya (status Upgraded, butang mati)" % [i + 1, NAMA[i]])
		_set_bahan(0, 0, 0)
		kilang.call("_segarkan_menu")
		await get_tree().process_frame
		_semak(kapal.global_position == sebelum and status.text == "Upgraded",
			"b8%d: bahan %s ditolak penuh dan kapal kekal di tempat" % [i + 1, NAMA[i]])

	# Keluar/masuk kilang: semua upgrade kekal dan kad tunjuk Upgraded.
	kapal.global_position = kilang.global_position + Vector2(300.0, 0.0)
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	var kad_hilang: bool = not skrol.visible
	for kad in kad_senarai:
		if (kad["panel"] as Control).visible:
			kad_hilang = false
	for i in 5:
		if not bool(kapal.call("sudah_upgrade", ID[i])):
			kad_hilang = false
	_semak(kad_hilang and butang.disabled,
		"b9: kapal keluar kilang -> kad tersembunyi, semua upgrade kekal pada kapal")
	kapal.global_position = kilang.global_position
	await get_tree().process_frame
	kilang.call("_segarkan_menu")
	await get_tree().process_frame
	var semua_upgraded: bool = true
	for i in 5:
		if (kad_senarai[i]["status"] as Label).text != "Upgraded":
			semua_upgraded = false
	_semak(semua_upgraded and butang.disabled,
		"b10: kapal masuk semula -> kelima-lima kad tunjuk Upgraded, butang Upgrade mati")

	# --- Kesan setiap upgrade ---
	_semak(absf(float(kapal.call("_kos_tenaga_gerak")) - 2.0) <= 0.001,
		"e1: Efficient Energy kurangkan tenaga bergerak 20%% (2.5 -> %.2f/s)"
		% float(kapal.call("_kos_tenaga_gerak")))
	_semak(absf(float(kapal.get("hp_maks")) - 75.0) <= 0.01
		and absf(float(kapal.get("hp")) - 75.0) <= 0.01,
		"e2: Reinforced Hull naikkan HP maksimum 50 -> %.0f dan HP semasa %.0f"
		% [float(kapal.get("hp_maks")), float(kapal.get("hp"))])
	var label_hp: Label = kapal.get("_label_hp")
	var label_tenaga: Label = kapal.get("_label_tenaga")
	_semak(label_hp != null and label_hp.text == "75/75"
		and label_tenaga != null and label_tenaga.text == "100/100",
		"e3: paparan HUD HP/tenaga dikemas kini (%s, %s)"
		% [label_hp.text if label_hp != null else "tiada",
			label_tenaga.text if label_tenaga != null else "tiada"])

	# Harvest Module: 5 drop bagi 4 ketukan (sebelum ini 4 drop bagi 4 ketukan).
	var kapal_harvest: Node2D = _buat_kapal(Vector2(3000.0, 0.0))
	await get_tree().process_frame
	var stub := _buat_stub_drop()
	for _k in 4:
		kapal_harvest.call("_beri_hasil", stub)
	_semak(_jumlah_simpanan(kapal_harvest) == 4,
		"e4: tanpa Harvest Module 4 ketukan = 4 drop (%d)" % _jumlah_simpanan(kapal_harvest))
	kapal_harvest.call("pasang_upgrade", "harvest_module")
	(kapal_harvest.get("simpanan") as Array).clear()
	for _k in 4:
		kapal_harvest.call("_beri_hasil", stub)
	_semak(_jumlah_simpanan(kapal_harvest) == 5,
		"e5: Harvest Module +25%% -> 4 ketukan = 5 drop (%d)"
		% _jumlah_simpanan(kapal_harvest))

	# Power Drill: damage mob 3 -> 5; AOE kekal kena, objek lombong kekal 1.
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	_set_ujian_lombong(kapal)
	var husk: CharacterBody2D = _buat_husk(kapal.global_position + Vector2(0.0, -19.0), 20)
	await get_tree().process_frame
	await get_tree().physics_frame
	_lombong(kapal, 0.6)
	_semak(int(husk.get("hp")) == 15,
		"e6: Power Drill +2 damage -> satu ketukan tolak 5 (20 -> %d)" % int(husk.get("hp")))
	husk.global_position = Vector2(900.0, 900.0)
	await get_tree().process_frame
	_lombong(kapal, 0.2)

	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = kapal.global_position + Vector2(0.0, -19.0)
	meteor.set("global_center_position", kapal.global_position + Vector2(0.0, -19.0))
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	var hp_meteor: int = int(meteor.get("hp"))
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(meteor.get("hp")) == hp_meteor - 1,
		"e7: objek lombong kekal 1 damage setiap ketukan (%d -> %d)"
		% [hp_meteor, int(meteor.get("hp"))])
	meteor.global_position = Vector2(900.0, 900.0)

	# --- Simpanan dan kemusnahan ---
	var data_simpan: Dictionary = kapal.get_node("SaveComponent").get_data()
	var simpan_lengkap: bool = true
	for kunci in ["upgrade_gerudi", "upgrade_efisien_tenaga", "upgrade_reinforced_hull",
			"upgrade_harvest_module", "upgrade_power_drill"]:
		if not bool(data_simpan.get(kunci, false)):
			simpan_lengkap = false
	_semak(simpan_lengkap, "e8: data simpanan menyimpan kelima-lima upgrade")
	var kapal_simpan: Node2D = _buat_kapal(Vector2(4000.0, 0.0))
	await get_tree().process_frame
	kapal_simpan.call("pakai_data_simpanan_tambahan", data_simpan)
	await get_tree().process_frame
	var simpan_ok: bool = true
	for i in 5:
		if not bool(kapal_simpan.call("sudah_upgrade", ID[i])):
			simpan_ok = false
	_semak(simpan_ok and absf(float(kapal_simpan.get("hp_maks")) - 75.0) <= 0.01
		and absf(float(kapal_simpan.call("_kos_tenaga_gerak")) - 2.0) <= 0.001
		and int(kapal_simpan.call("_kerosakan_mob_berkesan")) == 5,
		"e9: kapal dimuat semula kekal semua upgrade dan kesannya (HP 75, tenaga 2.0, damage 5)")
	kapal_simpan.call("take_damage", 999.0)
	await get_tree().process_frame
	var hilang_semua: bool = true
	for i in 5:
		if bool(kapal_simpan.call("sudah_upgrade", ID[i])):
			hilang_semua = false
	_semak(hilang_semua and absf(float(kapal_simpan.get("hp_maks")) - 50.0) <= 0.01
		and absf(float(kapal_simpan.call("_kos_tenaga_gerak")) - 2.5) <= 0.001
		and int(kapal_simpan.call("_kerosakan_mob_berkesan")) == 3,
		"e10: kapal musnah -> semua upgrade hilang, HP maksimum 50, tenaga 2.5, damage 3")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)


## Pastikan tiada sasaran lama atau pemasa lombong menghalang ketukan baharu.
func _set_ujian_lombong(kapal: Node2D) -> void:
	kapal.set("_sasaran_lombong", null)
	kapal.set("_masa_lombong", 0.0)
