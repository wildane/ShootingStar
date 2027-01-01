extends Node2D

## Ujian headless panel ikon perabot BuildSystem (HUD kiri atas):
## - 12 ikon disusun 2 kolum, ikut urutan asal (2 setiap baris).
## - Butang HUD kiri (tukul, threat, rumah) turun bawah HUD atas
##   (Weight/HP/tenaga).
## - Panel keluar di kanan ikon tukul, sebaris dengannya, dan tidak bertindih
##   dengan HUD atas.
## - Saiz ikon 32x32, label nama, warna dan gaya asal dikekalkan.
## - Butang bina masih membuka dan menutup panel.
## Diuji pada iPhone portrait (280 x 606, inset 33.75) dan PC (1280 x 720).

const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const SafeArea := preload("res://scene/ui/SafeArea.gd")
const INSET_IPHONE: float = 33.75
const URUTAN: Array[String] = [
	"ResearchTableButton", "FabricatorButton", "UpgradeStationButton",
	"SmelterButton", "KitchenTableButton", "SolarModuleButton",
	"PowerInverterButton", "ChargingStationButton", "TurretButton",
	"StorageButton", "SpaceFactoryButton", "OxygenDiffuserButton",
]
const NAMA: Array[String] = [
	"Research", "Fabricator", "Upgrade", "Smelter", "Kitchen", "Solar",
	"Inverter", "Charger", "Turret", "Storage", "Factory", "Oxygen",
]

var lulus: bool = true

func _ready() -> void:
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _dekat(a: float, b: float) -> bool:
	return absf(a - b) <= 0.6

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _jalan() -> void:
	await _uji_skrin("IPHONE", Vector2i(280, 606), INSET_IPHONE)
	await _uji_skrin("PC", Vector2i(1280, 720), 0.0)
	SafeArea.inset_paksa = -1.0
	SafeArea.inset_bawah_paksa = -1.0
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)

func _uji_skrin(tag: String, saiz_tetingkap: Vector2i, inset: float) -> void:
	SafeArea.inset_paksa = inset
	SafeArea.inset_bawah_paksa = inset
	get_window().size = saiz_tetingkap
	NetworkManager.aktif = false
	await get_tree().process_frame
	var lvl: Node = LEVEL_SCENE.instantiate()
	add_child(lvl)
	await _tunggu(400)
	var skrin: Vector2 = get_viewport().get_visible_rect().size
	var build: Button = lvl.get_node_or_null(
		"CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/BuildButton") as Button
	var bs: Node = lvl.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer/BuildSystem")
	var panel: PanelContainer = lvl.get_node_or_null(
		"CanvasLayer/MarginContainer/VBoxContainer/BuildSystem/HBoxContainer/ItemsPanel") as PanelContainer
	var grid: GridContainer = null
	if panel != null:
		grid = panel.get_node_or_null("MarginContainer/HBoxContainer") as GridContainer
	var ada: bool = build != null and bs != null and panel != null and grid != null
	_semak(ada, "%s: nod BuildSystem/ItemsPanel wujud (skrin %.1f x %.1f)" % [tag, skrin.x, skrin.y])
	if not ada:
		lvl.queue_free()
		await _tunggu(40)
		return

	# 1) Susunan 2 kolum, 12 item ikut urutan asal.
	_semak(grid.columns == 2, "%s: GridContainer guna 2 kolum (columns=%d)" % [tag, grid.columns])
	_semak(grid.get_child_count() == 12,
		"%s: 12 item ikon kekal (bilangan=%d)" % [tag, grid.get_child_count()])
	var susunan_ok: bool = grid.get_child_count() == 12
	var gaya_ok: bool = true
	for i in grid.get_child_count():
		var bekas: Node = grid.get_child(i)
		var btn: Button = null
		var label: Label = null
		if bekas is VBoxContainer and bekas.get_child_count() >= 2:
			btn = bekas.get_child(0) as Button
			label = bekas.get_child(1) as Label
		if btn == null or label == null:
			susunan_ok = false
			gaya_ok = false
			continue
		if i < URUTAN.size():
			if str(btn.name) != URUTAN[i] or label.text != NAMA[i]:
				susunan_ok = false
		if btn.custom_minimum_size != Vector2(32, 32) or btn.icon == null \
				or not btn.flat or not btn.expand_icon or btn.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
			gaya_ok = false
		if label.custom_minimum_size != Vector2(32, 8) \
				or label.get_theme_font_size("font_size") != 5 \
				or not label.clip_text:
			gaya_ok = false
		if label.get_theme_color("font_color") != Color(0.86, 0.95, 1.0):
			gaya_ok = false
	_semak(susunan_ok, "%s: 11 ikon tersusun 2 kolum ikut urutan asal (2 setiap baris)" % tag)
	_semak(gaya_ok, "%s: saiz ikon 32x32, label nama, warna dan gaya panel kekal" % tag)

	# 2) Buka panel: turun di bawah HUD atas, tidak bertindih.
	build.emit_signal("pressed")
	await _tunggu(350)
	# Kedudukan 2 kolum: lajur = i % 2, baris = i / 2.
	var pos_lajur: Dictionary = {}
	var pos_baris: Dictionary = {}
	for i in grid.get_child_count():
		var bekas: Node = grid.get_child(i)
		if bekas.get_child_count() < 1 or not (bekas.get_child(0) is Control):
			continue
		var r: Rect2 = (bekas.get_child(0) as Control).get_global_rect()
		var lajur: int = i % 2
		var baris: int = i / 2
		if not pos_lajur.has(lajur):
			pos_lajur[lajur] = r.position.x
		if not pos_baris.has(baris):
			pos_baris[baris] = r.position.y
	_semak(pos_lajur.has(0) and pos_lajur.has(1)
			and _dekat(float(pos_lajur[1]) - float(pos_lajur[0]), 32.0),
		"%s: ikon lajur kedua 32 px di kanan lajur pertama (%.1f vs %.1f)"
		% [tag, pos_lajur.get(1, -1.0), pos_lajur.get(0, -1.0)])
	_semak(pos_baris.has(0) and pos_baris.has(1)
			and float(pos_baris[1]) > float(pos_baris[0]),
		"%s: baris kedua di bawah baris pertama (%.1f vs %.1f)"
		% [tag, pos_baris.get(1, -1.0), pos_baris.get(0, -1.0)])
	_semak(bool(bs.get("menu_terbuka")) and panel.visible,
		"%s: butang bina membuka panel ikon" % tag)
	var rp: Rect2 = panel.get_global_rect()
	var rb: Rect2 = build.get_global_rect()
	var hud: Node = lvl.get_node_or_null("CanvasLayer/PlayerHpHud")
	var susunan: HBoxContainer = null
	if hud != null:
		for anak in hud.get_children():
			if anak is HBoxContainer:
				susunan = anak as HBoxContainer
				break
	var ada_hud: bool = susunan != null
	_semak(ada_hud, "%s: HUD atas (Weight/HP/tenaga) wujud" % tag)
	if ada_hud:
		var rh: Rect2 = susunan.get_global_rect()
		_semak(not rp.intersects(rh),
			"%s: panel ikon tidak bertindih dengan HUD atas (panel %.1f..%.1f, HUD %.1f..%.1f)"
			% [tag, rp.position.y, rp.end.y, rh.position.y, rh.end.y])
		# Semua butang HUD kiri (tukul, threat, rumah) di bawah HUD atas.
		var kolum: Node = lvl.get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer")
		var kolum_ok: bool = kolum != null
		var kolum_bawah: float = 0.0
		if kolum != null:
			for anak in kolum.get_children():
				if not (anak is Control) or not (anak as Control).visible:
					continue
				var r: Rect2 = (anak as Control).get_global_rect()
				kolum_bawah = r.position.y if kolum_bawah == 0.0 else minf(kolum_bawah, r.position.y)
				if r.intersects(rh) or r.position.y < rh.end.y + 4.0:
					kolum_ok = false
		_semak(kolum_ok,
			"%s: butang HUD kiri (tukul, threat, rumah) turun bawah HUD atas (%.1f vs %.1f)"
			% [tag, kolum_bawah, rh.end.y])
	_semak(_dekat(rp.position.x, rb.position.x + rb.size.x)
			and _dekat(rp.position.y, rb.position.y),
		"%s: panel keluar di kanan ikon tukul, sebaris dengannya (x %.1f, y %.1f)"
		% [tag, rp.position.x, rp.position.y])
	_semak(rp.size.x <= 66.0 and rp.end.y <= skrin.y + 0.6,
		"%s: panel 2 kolum muat dalam skrin (lebar %.1f, bawah %.1f, skrin %.1f)"
		% [tag, rp.size.x, rp.end.y, skrin.y])
	# 3) Tutup panel.
	build.emit_signal("pressed")
	await _tunggu(120)
	_semak(not bool(bs.get("menu_terbuka")) and not panel.visible,
		"%s: butang bina menutup panel ikon" % tag)
	lvl.queue_free()
	await _tunggu(60)
