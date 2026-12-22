extends Node2D

## Ujian headless butang tab Player Inventory (panel Ship) dan butang ikon
## Ship Inventory (paparan Player Inventory), termasuk keadaan naik/tidak naik
## kapal dan anak panah halaman di tengah panel (SP).

const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const IkonWarna := preload("res://scene/ui/IkonWarna.gd")
const TEKSTUR_KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/spaceship.png")
const TEKSTUR_KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")
const IKON_PEMAIN := preload("res://scene/astro/base_state_player.png")

var lulus: bool = true
var _ui: Control = null
var _panel: Control = null

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _imej_sama(a: Texture2D, b: Texture2D) -> bool:
	if a == null or b == null:
		return false
	var ia: Image = a.get_image()
	var ib: Image = b.get_image()
	if ia == null or ib == null:
		return false
	return ia.get_size() == ib.get_size() and ia.get_data() == ib.get_data()

func _jalan() -> void:
	get_window().size = Vector2i(280, 480)
	await _tunggu(60)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.nama = ""

	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
	add_child(pemain)
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)

	var layar := CanvasLayer.new()
	layar.name = "LayarUji"
	layar.layer = 5
	add_child(layar)
	_ui = INVENTORI_UI.instantiate()
	layar.add_child(_ui)
	await _tunggu(80)
	_ui.call("show_inventory")
	await _tunggu(140)
	_panel = _ui.get("_panel") as Control
	_semak(_panel != null and _panel.visible, "T1: paparan Player Inventory terbuka")

	# --- Pager (< 1/1 >) di tengah panel secara mendatar.
	var pager := _panel.get("pager_beg") as Control
	await _tunggu(60)
	var pr: Rect2 = _panel.get_global_rect()
	var pgr: Rect2 = pager.get_global_rect()
	var lbl_hal := _panel.get("label_halaman_beg") as Label
	_semak(lbl_hal != null and absf(lbl_hal.get_global_rect().get_center().x - pr.get_center().x) <= 1.0,
		"T2: pager Player Inventory di tengah panel (%.1f vs %.1f)"
		% [lbl_hal.get_global_rect().get_center().x if lbl_hal != null else 0.0, pr.get_center().x])
	_semak(pr.encloses(pgr) and pgr.size.x >= 150.0,
		"T2b: pager satu baris dalam panel di kolum kiri footer (lebar %.1f, panel %.1f)"
		% [pgr.size.x, pr.size.x])
	_semak(pager.get_parent() == _panel.find_child("KolumKeterangan", true, false),
		"T2c: pager berada dalam kolum kiri footer yang sama dengan Close")

	# --- Tidak naik kapal: butang Ship Inventory tersembunyi.
	var btn_kapal := _panel.find_child("ButangShipInventory", true, false) as Button
	var label_nama := _panel.find_child("NamaKarakter", true, false) as Label
	await _tunggu(80)
	_semak(btn_kapal != null and label_nama != null,
		"T3: butang Ship Inventory dan nama pemain wujud")
	_semak(not btn_kapal.visible,
		"T4: butang Ship Inventory tersembunyi bila tidak naik kapal")

	# --- Naik kapal kecil: butang keluar, ikon ikut kapal kecil, di kiri nama.
	var kapal_kecil := SHIP_SCENE.instantiate()
	add_child(kapal_kecil)
	await _tunggu(150)
	kapal_kecil.set("_dipandu", true)
	await _tunggu(80)
	_semak(btn_kapal.visible, "T5: butang Ship Inventory keluar bila naik kapal kecil")
	var ikon_kecil := IkonWarna.ikon(TEKSTUR_KAPAL_KECIL, IkonWarna.BIRU, "kapal_biru")
	_semak(btn_kapal.icon == ikon_kecil
		and btn_kapal.icon.resource_path.ends_with("ikon_kapal_biru.png"),
		"T6: ikon butang ikut small ship (%s)" % btn_kapal.icon.resource_path)
	_semak(btn_kapal.get_parent() == label_nama.get_parent()
		and btn_kapal.get_global_rect().position.x < label_nama.get_global_rect().position.x,
		"T7: butang Ship Inventory sebelah kiri nama dalam baris yang sama")
	var bpr: Rect2 = btn_kapal.get_global_rect()
	_semak(pr.encloses(bpr) and bpr.position.x - pr.position.x <= 20.0
		and bpr.position.y - pr.position.y <= 20.0,
		"T8: butang di bucu kiri atas paparan Player Inventory (%s)" % str(bpr))
	_semak(btn_kapal.custom_minimum_size == Vector2(28.0, 28.0)
		and int(btn_kapal.get_theme_constant("icon_max_width")) == 18,
		"T9: saiz butang/ikon Ship Inventory 28x28/18")

	# --- Tekan butang Ship Inventory: buka panel Ship kapal kecil.
	btn_kapal.pressed.emit()
	await _tunggu(140)
	_semak(not _ui.visible, "T10: Player Inventory ditutup selepas tekan Ship Inventory")
	var panel_kapal = kapal_kecil.get("_panel_inventori")
	_semak(panel_kapal != null and panel_kapal.visible,
		"T11: panel Ship Inventory kapal kecil terbuka")
	if panel_kapal != null:
		var tab_pemain := panel_kapal.find_child("TabPemain", true, false) as Button
		var tab_stat := panel_kapal.find_child("TabStat", true, false) as Button
		var tab_inv := panel_kapal.find_child("TabInventori", true, false) as Button
		_semak(tab_pemain != null and tab_stat != null and tab_inv != null,
			"T12: tiga butang tab wujud dalam panel Ship")
		if tab_pemain != null and tab_stat != null and tab_inv != null:
			var ikon_pemain := IkonWarna.ikon(IKON_PEMAIN, IkonWarna.BIRU, "pemain_biru")
			_semak(tab_pemain.icon == ikon_pemain
				and tab_pemain.icon.resource_path.ends_with("ikon_pemain_biru.png"),
				"T13: ikon tab Player Inventory guna base_state_player glow biru (%s)"
				% tab_pemain.icon.resource_path)
			_semak(tab_pemain.custom_minimum_size == Vector2(28.0, 28.0)
				and int(tab_pemain.get_theme_constant("icon_max_width")) == 18,
				"T14: saiz tab Player Inventory 28x28/18")
			_semak(absf(tab_pemain.global_position.x - tab_stat.global_position.x) <= 0.5
				and tab_pemain.global_position.y > tab_stat.global_position.y
				and tab_stat.global_position.y > tab_inv.global_position.y,
				"T15: tab Player Inventory di bawah ikon kapal (x %.1f, y %.1f > %.1f)"
				% [tab_pemain.global_position.x, tab_pemain.global_position.y,
					tab_stat.global_position.y])
			var pk_rect: Rect2 = panel_kapal.get_global_rect()
			_semak(pk_rect.encloses(tab_pemain.get_global_rect()),
				"T16: tab Player Inventory berada dalam panel 264x472")
			# --- Tekan tab Player Inventory: buka semula paparan Player Inventory.
			tab_pemain.pressed.emit()
			await _tunggu(140)
			_semak(not panel_kapal.visible and _ui.visible and _panel.visible,
				"T17: tekan tab Player Inventory terus buka paparan Player Inventory")

	# --- Naik kapal lombong: ikon butang ikut PNG mining_ship.png.
	kapal_kecil.queue_free()
	await _tunggu(100)
	_panel.call("_kemas_kini_butang_kapal_pemain")
	await _tunggu(40)
	_semak(not btn_kapal.visible,
		"T18: butang Ship Inventory tersembunyi selepas keluar kapal")
	var lombong := MINING_SCENE.instantiate()
	add_child(lombong)
	await _tunggu(150)
	lombong.set("_dipandu", true)
	await _tunggu(100)
	_semak(btn_kapal.visible, "T19: butang Ship Inventory keluar bila naik Mining Ship")
	var ikon_lombong := IkonWarna.ikon(TEKSTUR_KAPAL_LOMBONG, IkonWarna.BIRU, "kapal_biru")
	_semak(btn_kapal.icon != null and _imej_sama(btn_kapal.icon, ikon_lombong)
		and not btn_kapal.icon.resource_path.ends_with("ikon_kapal_biru.png"),
		"T20: ikon butang ikut kapal lombong (mining_ship.png)")
	_semak(btn_kapal.get_parent() == label_nama.get_parent()
		and btn_kapal.get_global_rect().position.x < label_nama.get_global_rect().position.x,
		"T21: butang Mining Ship kekal di kiri nama")
	lombong.queue_free()
	await _tunggu(100)
	_panel.call("_kemas_kini_butang_kapal_pemain")
	await _tunggu(40)
	_semak(not btn_kapal.visible, "T22: butang Ship Inventory tersembunyi bila turun kapal")

	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
