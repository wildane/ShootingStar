extends Node2D

const HIVE := preload("res://scene/level_3/build_system/BeeHive/BeeHive_Actual.tscn")
const RS := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")
const PANEL_PATH := "CanvasLayer/MenuUI"
const LIST_PATH := "CanvasLayer/MenuUI/VBoxContainer/ScrollContainer/SenaraiKoloni"

var lulus: bool = true
var _gagal: int = 0

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false
		_gagal += 1

func _cari(nod: Node, nama: String) -> Node:
	if nod == null:
		return null
	if str(nod.name) == nama:
		return nod
	for a in nod.get_children():
		var h := _cari(a, nama)
		if h != null:
			return h
	return null

func _kad(list_box: Node, nama: String) -> Node:
	return list_box.get_node_or_null("Koloni" + nama) if list_box != null else null

func _label(nod: Node, nama: String) -> Label:
	var n := _cari(nod, nama) as Label if nod != null else null
	return n

func _kira_butang(nod: Node) -> Array:
	var hasil: Array = []
	if nod is Button:
		hasil.append(nod)
	for a in nod.get_children():
		hasil.append_array(_kira_butang(a))
	return hasil

func _semak_koloni(list_box: Node, nama: String, kap: int, unlocked: bool, tag: String) -> void:
	var kad := _kad(list_box, nama)
	var l_nama := _label(kad, "NamaKoloni")
	var l_status := _label(kad, "StatusKoloni")
	var l_kap := _label(kad, "KapasitiKoloni")
	var senarai := _cari(kad, "SenaraiPekerja") if kad != null else null
	var ok_nama: bool = l_nama != null and l_nama.text == nama
	var ok_kap: bool = l_kap != null and l_kap.text == "Capacity: %d" % kap
	var ok_status: bool = false
	if unlocked:
		ok_status = l_status != null and l_status.text == "Active: %d / %d" % [kap, kap]
	else:
		ok_status = l_status != null and l_status.text == "Locked"
	var bilangan: int = senarai.get_child_count() if senarai != null else -1
	var ok_bil: bool = bilangan == (kap if unlocked else 0)
	var ok_pekerja := true
	if senarai != null and unlocked:
		var jumlah := 0
		var semua_idle := true
		var koloni_ok := true
		for row in senarai.get_children():
			var p_nama := _label(row, "NamaPekerja")
			var p_kol := _label(row, "KoloniPekerja")
			var p_status := _label(row, "StatusPekerja")
			if p_nama == null or p_nama.text.strip_edges() == "" or not p_nama.text.contains(nama):
				ok_pekerja = false
			if p_kol == null or p_kol.text != nama:
				koloni_ok = false
			if p_status == null or p_status.text != "Idle":
				semua_idle = false
			jumlah += 1
		ok_pekerja = ok_pekerja and koloni_ok and semua_idle and jumlah == kap
	elif senarai != null and not unlocked:
		ok_pekerja = senarai.get_child_count() == 0
	_semak(kad != null and ok_nama and ok_kap and ok_status and ok_bil and ok_pekerja,
		"%s: %s kapasiti %d, %s, pekerja betul (%d)" % [tag, nama, kap,
			"unlocked" if unlocked else "Locked", bilangan])

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	RS.reset_unlock_sesi()
	call_deferred("_jalan")

func _keluar() -> void:
	RS.reset_unlock_sesi()
	print("UJIAN BEE HIVE UI: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)

func _jalan() -> void:
	await get_tree().process_frame
	var hive: StaticBody2D = HIVE.instantiate()
	add_child(hive)
	await get_tree().process_frame
	var panel := hive.get_node_or_null(PANEL_PATH) as Control
	var list_box := hive.get_node_or_null(LIST_PATH)
	var btn_close := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup") as Button
	var btn_demolish := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish") as Button
	var label_jumlah := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelJumlah") as Label
	var tajuk := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/Header/Tajuk") as Label
	var label_power := hive.get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus") as Label
	_semak(panel != null and panel.custom_minimum_size == Vector2(264, 472)
		and tajuk != null and tajuk.text == "Bee Hive"
		and btn_close != null and btn_close.text == "Close"
		and btn_close.custom_minimum_size == Vector2(0, 30)
		and btn_demolish != null and btn_demolish.text == "Demolish"
		and label_power != null and label_power.text == "Power: OFFLINE",
		"U1: panel 264x472 gaya Research Table, tajuk Bee Hive, butang Close sama")
	_semak(panel != null and not panel.visible, "U2: panel tertutup pada mulanya")

	# Buka panel: semua koloni Locked, tiada pekerja.
	hive.call("_buka_panel")
	await get_tree().process_frame
	_semak(panel != null and panel.visible, "U3: _buka_panel membuka panel")
	_semak(list_box != null and list_box.get_child_count() == 3
		and _cari(list_box, "KoloniAmber") != null and _cari(list_box, "KoloniNila") != null
		and _cari(list_box, "KoloniMagma") != null,
		"U4: tiga koloni Amber, Nila, Magma dipaparkan")
	_semak_koloni(list_box, "Amber", 6, false, "U5")
	_semak_koloni(list_box, "Nila", 8, false, "U6")
	_semak_koloni(list_box, "Magma", 5, false, "U7")
	_semak(label_jumlah != null and label_jumlah.text == "Active workers: 0 / 19",
		"U8: jumlah aktif 0 / 19 bila semua koloni terkunci")
	var butang := _kira_butang(panel)
	var teks_butang: Array = []
	for b in butang:
		teks_butang.append((b as Button).text)
	_semak(butang.size() == 2 and teks_butang.has("Close") and teks_butang.has("Demolish"),
		"U9: tiada butang tugasan, hanya Close dan Demolish")

	# Tutup melalui butang Close.
	if btn_close != null:
		btn_close.emit_signal("pressed")
	_semak(panel != null and not panel.visible, "U10: butang Close menutup panel")

	# Unlock Amber: hanya senarai Amber muncul.
	RS.tambah_unlock_sesi(["bee_worker_amber"])
	hive.call("_buka_panel")
	await get_tree().process_frame
	_semak(panel != null and panel.visible, "U11: panel boleh dibuka semula")
	_semak_koloni(list_box, "Amber", 6, true, "U12")
	_semak_koloni(list_box, "Nila", 8, false, "U13")
	_semak_koloni(list_box, "Magma", 5, false, "U14")
	_semak(label_jumlah != null and label_jumlah.text == "Active workers: 6 / 19",
		"U15: jumlah aktif 6 / 19 dengan Amber sahaja")
	var pekerja_amber := 0
	var kad_a := _kad(list_box, "Amber")
	var sen_a := _cari(kad_a, "SenaraiPekerja") if kad_a != null else null
	if sen_a != null:
		pekerja_amber = sen_a.get_child_count()
	var baris_pertama := sen_a.get_child(0) if sen_a != null and sen_a.get_child_count() > 0 else null
	var nama_p := _label(baris_pertama, "NamaPekerja")
	var koloni_p := _label(baris_pertama, "KoloniPekerja")
	var status_p := _label(baris_pertama, "StatusPekerja")
	_semak(pekerja_amber == 6 and nama_p != null and nama_p.text != ""
		and koloni_p != null and koloni_p.text == "Amber"
		and status_p != null and status_p.text == "Idle",
		"U16: setiap pekerja tunjuk nama, koloni Amber dan status Idle")

	# Unlock Nila dan Magma: semua pekerja disenaraikan.
	RS.tambah_unlock_sesi(["bee_worker_nila", "bee_worker_magma"])
	hive.call("_buka_panel")
	await get_tree().process_frame
	_semak_koloni(list_box, "Amber", 6, true, "U17")
	_semak_koloni(list_box, "Nila", 8, true, "U18")
	_semak_koloni(list_box, "Magma", 5, true, "U19")
	_semak(label_jumlah != null and label_jumlah.text == "Active workers: 19 / 19",
		"U20: jumlah aktif 19 / 19 bila semua koloni unlocked")
	var total_pekerja := 0
	for n in ["Amber", "Nila", "Magma"]:
		var s := _cari(_kad(list_box, n), "SenaraiPekerja")
		if s != null:
			total_pekerja += s.get_child_count()
	_semak(total_pekerja == 19, "U21: jumlah pekerja 6 + 8 + 5 = 19")

	# Tutup semula.
	hive.call("_on_butang_tutup_pressed")
	_semak(panel != null and not panel.visible, "U22: _on_butang_tutup_pressed menutup panel")
	hive.call("_buka_panel")
	await get_tree().process_frame
	_semak(panel != null and panel.visible, "U23: panel boleh dibuka semula selepas tutup")
	hive.queue_free()
	await get_tree().process_frame
	_keluar()
