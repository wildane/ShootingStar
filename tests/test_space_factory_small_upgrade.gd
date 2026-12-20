extends Node2D

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

var lulus: bool = true
var _inv: Node

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame
	await get_tree().physics_frame

func _set_bahan(steel: int, silica: int, ice: int) -> void:
	_inv.senarai_barang = []
	for data in [["item_0009", "Steel", steel], ["item_0003", "Raw Silica", silica], ["item_0002", "Meteorite Ice", ice]]:
		if int(data[2]) > 0:
			_inv.senarai_barang.append({"id": data[0], "nama": data[1], "kuantiti": int(data[2])})

func _tekan_tab(kilang: Node, indeks: int) -> void:
	(kilang.get("_butang_tab")[indeks] as Button).pressed.emit()

func _klik(kad: PanelContainer) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	kad.gui_input.emit(ev)

func _nama_kad(senarai: Array) -> Array:
	var hasil: Array = []
	for kad in senarai:
		hasil.append(str((kad["nama"] as Label).text))
	return hasil

func _panel_visible(senarai: Array) -> int:
	var n: int = 0
	for kad in senarai:
		if (kad["panel"] as Control).visible:
			n += 1
	return n

func _jalan() -> void:
	_inv = get_node("/root/InventoryManager")
	_set_bahan(100, 100, 100)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = ""
	NetworkManager.email = ""

	var kilang: Node2D = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	await _tunggu()
	kilang.call("_buka_menu")
	await _tunggu()
	var panel_u: PanelContainer = (kilang.get("_kad_upgrade") as Dictionary)["panel"]
	var kad_u: Array = kilang.get("_kad_upgrade_senarai")
	var kad_k: Array = kilang.get("_kad_upgrade_kecil_senarai")
	var butang: Button = kilang.get("_butang_craft")

	# 1) Mining Ship masuk dahulu: tab Upgrade tunjuk 5 kad (4 + 1 halaman 2).
	var lombong: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(lombong)
	lombong.global_position = kilang.global_position
	await _tunggu()
	_tekan_tab(kilang, 2)
	await _tunggu()
	_semak(kilang.get("_kapal_repair") == lombong and kilang.get("_kapal_upgrade") == lombong
		and str(kilang.get("_mod_upgrade")) == "lombong",
		"m1: Mining Ship dikesan untuk Repair dan Upgrade")
	_semak(kad_u.size() == 5 and kad_k.size() == 4 and _panel_visible(kad_u) == 4
		and _panel_visible(kad_k) == 0,
		"m2: Mining Ship tunjuk 5 kad upgrade (halaman 1: %d kad)" % _panel_visible(kad_u))
	_semak((kilang.get("_kawalan_halaman_upgrade") as Control).visible,
		"m3: kawalan halaman Mining Ship kelihatan")

	# 2) Keluarkan Mining Ship (posisi jauh), bawa Small Ship masuk.
	lombong.global_position = kilang.global_position + Vector2(400.0, 0.0)
	await _tunggu()
	_semak(kilang.get("_kapal_repair") == null and kilang.get("_kapal_upgrade") == null
		and _panel_visible(kad_u) == 0 and _panel_visible(kad_k) == 0,
		"m4: Mining Ship keluar -> tiada kad Repair/Upgrade")
	var kecil: Node2D = KAPAL_KECIL.instantiate()
	add_child(kecil)
	kecil.global_position = kilang.global_position
	await _tunggu()
	_semak(kilang.get("_kapal_repair") == kecil,
		"s1: kad Repair detect Small Ship")
	_semak(kilang.get("_kapal_upgrade") == kecil and str(kilang.get("_mod_upgrade")) == "kecil"
		and kad_k.size() == 4 and _panel_visible(kad_k) == 4 and _panel_visible(kad_u) == 0,
		"s2: Small Ship dalam kilang -> tab Upgrade tunjuk 4 kad (visible=%d)" % _panel_visible(kad_k))
	_semak(not (kilang.get("_kawalan_halaman_upgrade") as Control).visible,
		"s3: kawalan halaman Mining Ship tersembunyi untuk Small Ship")
	var nama: Array = _nama_kad(kad_k)
	_semak(nama == ["Energy Capacity", "Engine Speed", "Railgun Damage", "Hull HP"],
		"s4: nama 4 kad betul (%s)" % str(nama))
	var ikon_ok: bool = true
	var jangka_ikon: Array = ["upgrade_energy.png", "upgrade_speed.png", "upgrade_damage.png", "upgrade_hp.png"]
	for i in kad_k.size():
		var tex: TextureRect = kad_k[i]["ikon"]
		if tex.texture == null or not tex.texture.resource_path.ends_with(jangka_ikon[i]):
			ikon_ok = false
	_semak(ikon_ok, "s5: 4 kad guna ikon PNG upgrade baharu")
	_semak(str((kilang.get("_nama_kepala_upgrade") as Label).text) == "Small Spaceship"
		and (kilang.get("_ikon_kepala_upgrade") as TextureRect).texture.resource_path.ends_with("spaceship.png"),
		"s6: header tab Upgrade papar Small Spaceship")

	# 3) Popup penerangan boleh dibuka (klik pertama pilih, klik kedua popup).
	var kad_energy: PanelContainer = kad_k[0]["panel"]
	_klik(kad_energy)
	await _tunggu(1)
	_semak(not (kilang.get("_popup_upgrade") as Control).visible,
		"s7: klik pertama pilih kad sahaja")
	_klik(kad_energy)
	await _tunggu(1)
	var popup: Control = kilang.get("_popup_upgrade")
	_semak(popup != null and popup.visible
		and (kilang.get("_popup_tajuk") as Label).text == "Energy Capacity"
		and (kilang.get("_popup_ikon") as TextureRect).texture.resource_path.ends_with("upgrade_energy.png"),
		"s8: klik kedua buka popup penerangan Energy Capacity dengan ikon betul")
	kilang.call("_tutup_popup_upgrade")
	await _tunggu(1)

	# 4) Upgrade berjaya dalam SP (bahan cukup).
	_semak(not butang.disabled and butang.text == "Upgrade",
		"s9: kad dipilih + bahan cukup -> butang Upgrade aktif")
	butang.pressed.emit()
	await _tunggu(1)
	var popup_sah: Control = kilang.get("_popup_pengesahan")
	_semak(popup_sah != null and popup_sah.visible and int(kecil.call("level_upgrade", "tenaga")) == 0,
		"s10: tekan Upgrade buka popup pengesahan dahulu")
	(kilang.get("_butang_sah_pengesahan") as Button).pressed.emit()
	await _tunggu()
	_semak(int(kecil.call("level_upgrade", "tenaga")) == 1
		and _inv.bilangan_item("item_0009") == 88 and _inv.bilangan_item("item_0003") == 92
		and _inv.bilangan_item("item_0002") == 97,
		"s11: sahkan upgrade -> Energy Lv 1, bahan ditolak (Steel %d, Silica %d, Ice %d)" % [_inv.bilangan_item("item_0009"), _inv.bilangan_item("item_0003"), _inv.bilangan_item("item_0002")])
	_semak(_panel_visible(kad_k) == 4 and (kad_k[0]["level"] as Label).text == "Lv 1/5",
		"s12: selepas upgrade, 4 kad kekal dan level papar Lv 1/5 (%s)" % (kad_k[0]["level"] as Label).text)

	# 5) Kad Repair Small Ship masih berfungsi.
	_tekan_tab(kilang, 1)
	await _tunggu()
	_semak(kilang.get("_kapal_repair") == kecil
		and ((kilang.get("_kad_repair") as Dictionary)["nama"] as Label).text == "Small Spaceship",
		"s13: tab Repair masih detect Small Ship")
	_tekan_tab(kilang, 2)
	await _tunggu()

	# 6) Tiada semakan pemilik: kad upgrade keluar dan upgrade berjaya walaupun
	# pemain bukan pemilik kapal (termasuk kapal tanpa pemilik kosong).
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "7"
	NetworkManager.email = "pemilik@shootingstar.test"
	kecil.set("_pemilik_kapal", "pemilik@shootingstar.test")
	kilang.call("_segarkan_menu")
	await _tunggu()
	_semak(kilang.get("_kapal_upgrade") == kecil and _panel_visible(kad_k) == 4,
		"p1: MP pemilik sendiri (email sama, user_id id sambungan) -> 4 kad keluar")
	NetworkManager.email = "bukanpemilik@shootingstar.test"
	kecil.set("_pemilik_kapal", "oranglain@shootingstar.test")
	kilang.call("_segarkan_menu")
	await _tunggu()
	_semak(kilang.get("_kapal_upgrade") == kecil and _panel_visible(kad_k) == 4,
		"p2: MP bukan pemilik -> 4 kad upgrade tetap keluar")
	NetworkManager.aktif = false
	NetworkManager.email = ""
	_set_bahan(100, 100, 100)
	kilang.set("_indeks_upgrade", 1)
	kilang.set("_kad_upgrade_terpilih", true)
	kilang.call("_on_upgrade")
	await _tunggu()
	_semak(int(kecil.call("level_upgrade", "kelajuan")) == 1 \
		and _inv.bilangan_item("item_0009") == 90 and _inv.bilangan_item("item_0003") == 94 \
		and _inv.bilangan_item("item_0002") == 96,
		"p2b: SP bukan pemilik berjaya upgrade Engine Speed kapal orang lain")
	kecil.set("_pemilik_kapal", "")
	kilang.call("_segarkan_menu")
	await _tunggu()
	_semak(kilang.get("_kapal_upgrade") == kecil and _panel_visible(kad_k) == 4,
		"p3: MP/SP kapal tanpa pemilik kosong -> 4 kad tetap keluar")
	_set_bahan(100, 100, 100)
	kilang.set("_indeks_upgrade", 2)
	kilang.set("_kad_upgrade_terpilih", true)
	kilang.call("_on_upgrade")
	await _tunggu()
	_semak(int(kecil.call("level_upgrade", "kerosakan")) == 1 \
		and _inv.bilangan_item("item_0009") == 85 and _inv.bilangan_item("item_0003") == 94 \
		and _inv.bilangan_item("item_0002") == 98,
		"p3b: SP kapal tanpa pemilik berjaya upgrade Railgun Damage")
	NetworkManager.aktif = false
	NetworkManager.user_id = ""
	NetworkManager.email = ""

	# 7) Mining Ship semula selepas Small Ship: masih 5 kad.
	kecil.global_position = kilang.global_position + Vector2(400.0, 0.0)
	lombong.global_position = kilang.global_position
	await _tunggu()
	_semak(kilang.get("_kapal_upgrade") == lombong and str(kilang.get("_mod_upgrade")) == "lombong"
		and _panel_visible(kad_u) == 4 and _panel_visible(kad_k) == 0,
		"m5: Mining Ship masuk semula -> 5 kad (halaman 1: %d kad)" % _panel_visible(kad_u))
	(kilang.get("_butang_halaman_upgrade_seterusnya") as Button).pressed.emit()
	await _tunggu()
	_semak(_panel_visible(kad_u) == 1 and _panel_visible(kad_k) == 0,
		"m6: halaman 2 Mining Ship tunjuk kad kelima")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
