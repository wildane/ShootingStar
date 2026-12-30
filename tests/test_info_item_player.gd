extends Node2D

## Ujian UI info item Player Inventory (panel yang sama untuk SP & MP):
## nama di atas; baris 1 = penerangan tool dari data item; baris 2 =
## "Durability X/Y   Weight Z" (tanpa durability: Weight sahaja).
## "1 units" dibuang untuk item durable satu unit; item stack kekal kuantiti.
## Ruang info 50 px dan panel 264 x 472 tidak berubah.

const SHIP_PANEL := preload("res://scene/level_3/build_system/Spaceship/ShipInventoryPanel.gd")

var lulus: bool = true
var _panel: Control = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame

func _papar(data: Dictionary) -> void:
	_panel.call("_papar_keterangan", data, false)
	await _tunggu(3)

func _data(id: String, nama: String, dura: int = -1, qty: int = 1, scene_path: String = "") -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": scene_path, "kuantiti": qty,
	}
	if dura >= 0:
		d["durability"] = dura
	return d

func _semak_ruang(awalan: String) -> void:
	var ket := _panel.find_child("Keterangan", true, false) as Control
	var nama := _panel.find_child("LabelNama", true, false) as Label
	var butiran := _panel.find_child("LabelButiran", true, false) as Label
	var maklumat := _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(_panel.size.is_equal_approx(Vector2(264.0, 472.0)),
		"%s: saiz panel kekal 264 x 472 (%s)" % [awalan, str(_panel.size)])
	_semak(ket != null and absf(ket.size.y - 50.0) <= 0.5,
		"%s: ruang info kekal 50 px (%s)" % [awalan, str(ket.size.y if ket != null else -1.0)])
	if ket == null or nama == null or butiran == null or maklumat == null:
		_semak(false, "%s: nod info wujud" % awalan)
		return
	var kr: Rect2 = ket.get_global_rect()
	_semak(nama.get_global_rect().position.y >= kr.position.y - 0.5
			and nama.get_global_rect().position.y < kr.end.y,
		"%s: nama item kekal di atas dalam ruang info" % awalan)
	if butiran.visible and butiran.text != "":
		_semak(butiran.get_global_rect().position.y >= nama.get_global_rect().end.y - 0.5
				and butiran.get_global_rect().position.y < maklumat.get_global_rect().position.y + 0.5,
			"%s: baris penerangan di bawah nama" % awalan)
	_semak(maklumat.get_global_rect().position.y >= nama.get_global_rect().end.y - 0.5,
		"%s: baris durability/weight di bawah nama" % awalan)
	_semak(kr.encloses(nama.get_global_rect()) and kr.encloses(maklumat.get_global_rect()),
		"%s: teks info kekal dalam ruang 50 px" % awalan)

func _uji_durable_tool() -> void:
	# Steel Pickaxe: tiada scene_path dalam data ujian -> description dibaca dari scene item.
	await _papar(_data("item_0044", "Steel Pickaxe", 25))
	var nama := _panel.find_child("LabelNama", true, false) as Label
	var butiran := _panel.find_child("LabelButiran", true, false) as Label
	var maklumat := _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(nama.text == "Steel Pickaxe", "P1: nama Steel Pickaxe kekal di atas (%s)" % nama.text)
	_semak(butiran.visible and butiran.text == "Harvests corpses.",
		"P2: baris penerangan Pickaxe = 'Harvests corpses.' (%s)" % butiran.text)
	var teks_mak := maklumat.text
	_semak(maklumat.visible and teks_mak.contains("Durability 25/100")
			and teks_mak.contains("Weight 2")
			and teks_mak.find("Durability 25/100") < teks_mak.find("Weight 2"),
		"P3: baris kedua Durability 25/100 dulu, kemudian Weight 2 (%s)" % teks_mak)
	_semak(not butiran.text.contains("units") and not teks_mak.contains("units"),
		"P4: '1 units' dibuang untuk item durable satu unit")
	await _semak_ruang("P5")

	# Steel Drill: durability + penerangan berbeza.
	await _papar(_data("item_0045", "Steel Drill", 81))
	butiran = _panel.find_child("LabelButiran", true, false) as Label
	maklumat = _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(butiran.text == "Mines rock.", "P6: baris penerangan Drill = 'Mines rock.' (%s)" % butiran.text)
	_semak(maklumat.text.contains("Durability 81/100") and maklumat.text.contains("Weight 2")
			and not maklumat.text.contains("units"),
		"P7: Drill papar Durability 81/100 + Weight 2 tanpa units (%s)" % maklumat.text)
	await _semak_ruang("P8")

	# Penerangan yang memang ada dalam data item diutamakan.
	var dengan_data := _data("item_0044", "Steel Pickaxe", 50)
	dengan_data["description"] = "Custom tool text."
	await _papar(dengan_data)
	butiran = _panel.find_child("LabelButiran", true, false) as Label
	_semak(butiran.text == "Custom tool text.",
		"P9: description dalam data item dipaparkan (%s)" % butiran.text)

	# Item durable tanpa penerangan: baris penerangan kosong/tersembunyi, terus ke baris 2.
	await _papar(_data("item_0042", "Basic EVA Jetpack", 79))
	butiran = _panel.find_child("LabelButiran", true, false) as Label
	maklumat = _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	var nama2 := _panel.find_child("LabelNama", true, false) as Label
	_semak((not butiran.visible or butiran.text == ""),
		"P10: item tiada penerangan -> baris penerangan kosong (%s)" % butiran.text)
	_semak(maklumat.visible and maklumat.text.contains("Durability 79/100")
			and maklumat.get_global_rect().position.y <= nama2.get_global_rect().end.y + 4.0,
		"P11: item tiada penerangan terus ke baris durability/weight (%s)" % maklumat.text)
	await _semak_ruang("P12")

func _uji_tanpa_durability() -> void:
	# Item stack: kuantiti dikekalkan, tiada durability.
	await _papar(_data("item_0009", "Steel", -1, 98))
	var butiran := _panel.find_child("LabelButiran", true, false) as Label
	var maklumat := _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak(butiran.visible and butiran.text.begins_with("98 units"),
		"P13: item stack kekal papar kuantiti (%s)" % butiran.text)
	_semak(maklumat.visible and maklumat.text.contains("Weight 294")
			and not maklumat.text.contains("Durability"),
		"P14: item tanpa durability papar Weight sahaja (%s)" % maklumat.text)
	await _semak_ruang("P15")

	# Item satu unit tanpa durability: tiada "1 units", papar Weight sahaja di baris maklumat.
	await _papar(_data("item_0004", "Rock Anomaly", -1, 1))
	butiran = _panel.find_child("LabelButiran", true, false) as Label
	maklumat = _panel.find_child("LabelMaklumat", true, false) as RichTextLabel
	_semak((not butiran.visible or butiran.text == ""),
		"P16: item satu unit tanpa durability tiada '1 units' (%s)" % butiran.text)
	_semak(maklumat.visible and maklumat.text.contains("Weight 2")
			and not maklumat.text.contains("Durability"),
		"P17: item tanpa durability papar Weight sahaja (%s)" % maklumat.text)

func _jalan() -> void:
	get_window().size = Vector2i(280, 480)
	await _tunggu(4)
	_panel = SHIP_PANEL.new()
	add_child(_panel)
	_panel.sediakan(null, "pemain")
	_panel.show_inventory()
	await _tunggu(6)
	await _uji_durable_tool()
	await _uji_tanpa_durability()
	_panel.queue_free()
	await _tunggu(2)
	NetworkManager.aktif = false
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
