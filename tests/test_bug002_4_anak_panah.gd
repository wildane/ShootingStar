extends Node2D

## Ujian kecil Bug 002-4: butang Up/Down inventori kapal dan Storage guna
## ikon anak panah, saiz butang 30x18 dikekalkan, ikon muat dan tidak terpotong.
const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const IKON_NAIK := preload("res://scene/ui/arrow_up.svg")
const IKON_TURUN := preload("res://scene/ui/arrow_down.svg")

class KapalPalsu extends Node2D:
	var simpanan: Array[Dictionary] = []
	func _cari(id: String):
		for e in simpanan:
			if str(e.get("id", "")) == id:
				return e
		return null
	func boleh_simpan(_id: String) -> bool:
		return true
	func bilangan_simpanan(id: String) -> int:
		var e = _cari(id)
		return int(e.get("kuantiti", 0)) if e != null else 0
	func tambah_simpanan(data: Dictionary, banyak: int = 1) -> int:
		var e = _cari(str(data.get("id", "")))
		if e == null:
			var baru: Dictionary = {"id": str(data.get("id", "")), "nama": str(data.get("nama", "Item")),
				"ikon": data.get("ikon"), "ikon_path": str(data.get("ikon_path", "")),
				"scene_path": str(data.get("scene_path", "")), "kuantiti": 0}
			simpanan.append(baru)
			e = baru
		var ed: Dictionary = e
		ed["kuantiti"] = int(ed.get("kuantiti", 0)) + banyak
		return banyak
	func tolak_simpanan(id: String, banyak: int) -> int:
		var e = _cari(id)
		if e == null:
			return 0
		var ed: Dictionary = e
		var ada := int(ed.get("kuantiti", 0))
		var ambil := mini(ada, banyak)
		ed["kuantiti"] = ada - ambil
		if int(ed["kuantiti"]) <= 0:
			simpanan.erase(ed)
		return ambil

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ready() -> void:
	call_deferred("_jalan")

func _semak_butang(nama: String, btn: Button, ikon: Texture2D, tooltip: String) -> void:
	_semak(btn != null and btn.text == "" and btn.icon == ikon and btn.tooltip_text == tooltip,
		"%s: guna ikon anak panah (%s), tiada teks" % [nama, tooltip])
	if btn == null:
		return
	_semak(btn.icon.get_size() == Vector2(48.0, 48.0) and btn.expand_icon
		and btn.get_theme_constant("icon_max_width") == 16,
		"%s: ikon 48x48 diimport, expand_icon, had lebar 16 px" % nama)
	var gaya := btn.get_theme_stylebox("normal") as StyleBox
	_semak(gaya != null and gaya.content_margin_top <= 1.01 and gaya.content_margin_bottom <= 1.01,
		"%s: margin dalam kecil supaya ikon muat" % nama)
	_semak(btn.custom_minimum_size == Vector2(30.0, 18.0) and btn.size.x >= 29.9 and btn.size.y >= 17.9,
		"%s: saiz butang dikekalkan 30x18 (size %s)" % [nama, str(btn.size)])
	var r := btn.get_global_rect()
	_semak(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= 280.01 and r.end.y <= 480.01,
		"%s: butang berada dalam skrin 280x480 (%s)" % [nama, str(r)])

func _jalan() -> void:
	get_window().size = Vector2i(280, 480)
	await get_tree().process_frame
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [])
	inv.set("_memulihkan", false)

	var kapal := KapalPalsu.new()
	add_child(kapal)
	kapal.global_position = Vector2(140.0, 240.0)
	var lapis := CanvasLayer.new()
	add_child(lapis)
	var panel = SHIP_PANEL.new()
	lapis.add_child(panel)
	panel.sediakan(kapal, "kapal")
	await _tunggu(120)
	_semak_butang("K1", panel.butang_down_kapal, IKON_TURUN, "Down")
	_semak_butang("K2", panel.butang_up_kapal, IKON_NAIK, "Up")
	panel.queue_free()
	lapis.queue_free()
	kapal.queue_free()
	await get_tree().process_frame

	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(140.0, 240.0)
	await _tunggu(100)
	storage.menu_ui.show()
	await _tunggu(120)
	_semak_butang("S1", storage.butang_down_simpanan, IKON_TURUN, "Down")
	_semak_butang("S2", storage.butang_up_simpanan, IKON_NAIK, "Up")
	storage.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
