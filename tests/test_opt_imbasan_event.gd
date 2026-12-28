extends Node2D

## Ujian optimasi imbasan pokok pada event (SP dan MP guna logik sama):
## 1) SpaceshipActual._titik_atas_ui cache calon Control, masih kesan nod baharu/buang.
## 2) LapisanPanelUI daftar MenuUI dalam kumpulan, tiada traverse setiap panel tutup.
## 3) MapOverlay hadkan imbasan StaticBody2D kepada adegan semasa.

const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MAP_SCRIPT := preload("res://scene/ui/MapOverlay.gd")

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _jalan() -> void:
	await _tunggu()

	# --- 1) SpaceshipActual._titik_atas_ui ---
	var kapal := SHIP_SCENE.instantiate()
	add_child(kapal)
	await _tunggu()
	var kawalan_baru := Control.new()
	kawalan_baru.name = "KawalanUjiCache"
	kawalan_baru.position = Vector2(12.0, 14.0)
	kawalan_baru.size = Vector2(40.0, 30.0)
	kawalan_baru.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(kawalan_baru)
	await _tunggu()
	var pos_tekan := Vector2(20.0, 20.0)
	_semak(bool(kapal.call("_titik_atas_ui", pos_tekan)),
		"kapal: Control STOP baharu dikesan")
	_semak(bool(kapal.get("_calon_ui_siap")) and (kapal.get("_calon_ui") as Array).size() > 0,
		"kapal: cache calon Control dibina")
	var saiz_awal: int = (kapal.get("_calon_ui") as Array).size()
	_semak(bool(kapal.call("_titik_atas_ui", pos_tekan))
			and bool(kapal.get("_calon_ui_siap"))
			and (kapal.get("_calon_ui") as Array).size() == saiz_awal,
		"kapal: panggilan berulang guna cache yang sama")
	kawalan_baru.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_semak(not bool(kapal.call("_titik_atas_ui", pos_tekan)),
		"kapal: mouse_filter IGNORE tidak dikira")
	kawalan_baru.queue_free()
	await _tunggu(3)
	_semak(not bool(kapal.call("_titik_atas_ui", pos_tekan)),
		"kapal: Control yang dibuang tidak lagi dikira")
	var kawalan_lain := Control.new()
	kawalan_lain.name = "KawalanUjiSelepasBuang"
	kawalan_lain.position = Vector2(200.0, 210.0)
	kawalan_lain.size = Vector2(40.0, 30.0)
	kawalan_lain.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(kawalan_lain)
	await _tunggu()
	_semak(bool(kapal.call("_titik_atas_ui", Vector2(210.0, 220.0))),
		"kapal: cache diperbaharui untuk Control baharu selepas buang")
	kawalan_lain.queue_free()
	kapal.queue_free()
	await _tunggu(3)

	# --- 2) LapisanPanelUI: MenuUI guna kumpulan, tiada traverse setiap kali ---
	var panel := Control.new()
	panel.name = "PanelUjiCache"
	panel.visible = false
	add_child(panel)
	LapisanPanelUI.daftar_panel(panel, true)
	var menu := Control.new()
	menu.name = "MenuUI"
	menu.visible = false
	add_child(menu)
	await _tunggu()
	_semak(not LapisanPanelUI.panel_terbuka(get_tree(), true),
		"LapisanPanelUI: panel tertutup, MenuUI tersembunyi -> false")
	_semak(menu.is_in_group(LapisanPanelUI.GRUP_MENU_UI),
		"LapisanPanelUI: MenuUI didaftar dalam kumpulan")
	menu.visible = true
	_semak(LapisanPanelUI.panel_terbuka(get_tree(), true),
		"LapisanPanelUI: MenuUI kelihatan dikesan")
	menu.visible = false
	_semak(not LapisanPanelUI.panel_terbuka(get_tree(), true),
		"LapisanPanelUI: MenuUI disembunyikan -> false")
	menu.queue_free()
	await _tunggu(3)
	_semak(not LapisanPanelUI.panel_terbuka(get_tree(), true),
		"LapisanPanelUI: MenuUI dibuang tidak lagi dikesan")
	var menu2 := Control.new()
	menu2.name = "MenuUI"
	add_child(menu2)
	await _tunggu()
	_semak(menu2.is_in_group(LapisanPanelUI.GRUP_MENU_UI)
			and LapisanPanelUI.panel_terbuka(get_tree(), true),
		"LapisanPanelUI: MenuUI baharu didaftar automatik dan dikesan")
	menu2.queue_free()
	panel.queue_free()
	await _tunggu(3)

	# --- 3) MapOverlay: imbasan StaticBody2D hanya cawangan adegan semasa ---
	var peta = MAP_SCRIPT.new()
	add_child(peta)
	await _tunggu()
	var dalam := StaticBody2D.new()
	dalam.name = "BadanDalamAdeganUji"
	dalam.collision_layer = 2
	var cp_dalam := CollisionPolygon2D.new()
	cp_dalam.polygon = PackedVector2Array([
		Vector2(-20.0, -20.0), Vector2(20.0, -20.0), Vector2(20.0, 20.0), Vector2(-20.0, 20.0),
	])
	dalam.add_child(cp_dalam)
	add_child(dalam)
	dalam.global_position = Vector2(-120.0, 90.0)
	var luar := StaticBody2D.new()
	luar.name = "BadanLuarAdeganUji"
	luar.collision_layer = 2
	var cp_luar := CollisionPolygon2D.new()
	cp_luar.polygon = PackedVector2Array([
		Vector2(-20.0, -20.0), Vector2(20.0, -20.0), Vector2(20.0, 20.0), Vector2(-20.0, 20.0),
	])
	luar.add_child(cp_luar)
	get_tree().root.add_child(luar)
	luar.global_position = Vector2(5000.0, 5000.0)
	await _tunggu()
	var adegan_semasa := get_tree().current_scene
	_semak(adegan_semasa == self, "MapOverlay: adegan semasa ialah akar ujian")
	peta.call("buka", null, null, null, Vector2.ZERO, null)
	await _tunggu()
	var segmen: Array = peta.call("segmen_statik")
	var dekat_dalam: bool = false
	var dekat_luar: bool = false
	for s in segmen:
		var mid: Vector2 = ((s[0] as Vector2) + (s[1] as Vector2)) * 0.5
		if mid.distance_to(dalam.global_position) <= 40.0:
			dekat_dalam = true
		if mid.distance_to(luar.global_position) <= 40.0:
			dekat_luar = true
	_semak(dekat_dalam, "MapOverlay: StaticBody2D dalam adegan semasa dilukis")
	_semak(not dekat_luar, "MapOverlay: StaticBody2D luar adegan semasa tidak diimbas")
	_semak(int(peta.call("bilangan_bina_statik")) == 1,
		"MapOverlay: segmen statik masih dibina sekali")
	luar.queue_free()
	peta.queue_free()
	await _tunggu(3)

	print("LULUS=%s" % lulus)
	await _tunggu()
	get_tree().quit(0 if lulus else 1)
