extends Node2D

## Ujian headless UI durability Fabricator (SP + logik server MP):
## - Butang Repair/Scrap hanya untuk Fabricator (Smelter/Kitchen tiada).
## - Baris Scrap | < 1/2 > | Repair duduk di baris baharu atas grid output;
##   baris bawah hanya Close (kiri) dan Back/Demolish (kanan).
## - Butang Demolish jadi Back dalam panel Repair/Scrap dan kembali ke Craft.
## - Panel Repair tiada grid output dan tunjuk lebih banyak item (4 baris).
## - Panel Scrap kekal grid output kongsi craft; hasil scrap masuk slot sama.
## - Page count ikut item repair/scrap sebenar, bukan halaman resepi craft.
## - Server MP siar dapat_item sekali bagi setiap unit Craft/Repair/Scrap yang
##   siap (5 unit = 5 siaran), tiada bunyi untuk aksi gagal atau ditolak.

const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const IKON_BESI := "res://scene/Item/0001BasicIronOre/Image_959.png"
const IKON_STEEL := "res://scene/Item/0009Steel/Image_steel.png"
const IKON_OKSIGEN := "res://scene/Item/0011OxygenCan/Image_oxygen_can.png"
const WARNA_NORMAL := Color(0.72, 0.86, 0.95, 1.0)
const WARNA_MERAH := Color(1.0, 0.44, 0.44, 1.0)
const FAIL_INVENTORI := "user://pemain_inventori.json"

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true
var _simpan_inv: Array = []
var _sd_inv: Variant = null


func _ready() -> void:
	NetworkManager.aktif = false
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		_simpan_inv = inv.senarai_barang.duplicate(true)
	if FileAccess.file_exists(FAIL_INVENTORI):
		_sd_inv = FileAccess.get_file_as_bytes(FAIL_INVENTORI)
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _item(id: String, nama: String, q: int = 1, dura: int = -1) -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
	return d


func _set_inv(senarai: Array) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()


func _jumlah(senarai: Array, id: String) -> int:
	var n: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _jumlah_out(fab: Node, id: String) -> int:
	return _jumlah(fab.get("inventori_perabot"), id)


func _baris_visible(fab: Node) -> int:
	var n: int = 0
	for r in fab.get("_baris_durasi"):
		if (r["baris"] as Control).visible:
			n += 1
	return n


func _buat(scene: PackedScene, nama: String) -> Node2D:
	var n: Node2D = scene.instantiate()
	n.name = nama
	add_child(n)
	return n


func _uji_butang_fabricator_sahaja() -> void:
	var fab := _buat(FABRICATOR, "FabButang")
	await get_tree().process_frame
	var aksi := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap")
	var pager := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/HalamanResipi")
	_semak(aksi != null and pager != null
			and aksi.get_node_or_null("ButangScrap") != null
			and aksi.get_node_or_null("ButangRepair") != null,
		"F1: Fabricator ada baris baharu Scrap/< halaman >/Repair")
	_semak(fab.get("_panel_durasi") != null, "F2: Fabricator ada panel Repair/Scrap")
	fab.queue_free()
	await get_tree().process_frame

	for pasangan in [["Smelter", SMELTER], ["Kitchen", KITCHEN]]:
		var nama: String = str(pasangan[0])
		var p: Node2D = _buat(pasangan[1], "BukanFab_" + nama)
		await get_tree().process_frame
		var pager_p := p.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HalamanResipi")
		_semak(pager_p != null and pager_p.get_node_or_null("ButangScrap") == null
				and pager_p.get_node_or_null("ButangRepair") == null,
			"F3 %s: tiada butang Scrap/Repair" % nama)
		_semak(p.get("_panel_durasi") == null and str(p.get("_mod_perabot")) == "craft",
			"F4 %s: tiada panel Repair/Scrap dan kekal mod craft" % nama)
		var out := p.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BekasKotakOutput") as Control
		var demo := p.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish") as Button
		_semak(out != null and out.visible and demo != null and demo.text == "Demolish",
			"F5 %s: grid output dan butang Demolish asal kekal" % nama)
		p.queue_free()
		await get_tree().process_frame


func _uji_back_dan_visibiliti(fab: Node) -> void:
	_set_inv([])
	fab.call("_kemas_kini_ui")
	var senarai := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi") as Control
	var out := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BekasKotakOutput") as Control
	var jarak := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/JarakOutput") as Control
	var panel := fab.get("_panel_durasi") as Control
	var demo := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish") as Button
	var saiz_menu_awal: Vector2 = (fab.get_node("CanvasLayer/Pusat/MenuUI") as Control).size

	fab.call("_tukar_mod_perabot", "repair")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "repair" and panel.visible and not senarai.visible,
		"B1: mod Repair buka panel Repair dan sembunyi resepi Craft")
	_semak(out != null and not out.visible and jarak != null and not jarak.visible,
		"B2: panel Repair tiada grid slot output bawah")
	_semak(panel.size.y > 262.0,
		"B3: panel Repair dapat ruang lebih besar (%.1f > 262)" % panel.size.y)
	_semak(demo != null and demo.text == "Back",
		"B4: butang Demolish jadi Back dalam panel Repair")
	_semak((fab.get_node("CanvasLayer/Pusat/MenuUI") as Control).size == saiz_menu_awal,
		"B5: saiz menu kekal (%s)" % str(saiz_menu_awal))

	demo.pressed.emit()
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "craft" and not panel.visible and senarai.visible,
		"B6: Back tutup panel Repair dan kembali ke menu Craft")
	_semak(out != null and out.visible and demo.text == "Demolish",
		"B7: Back pulihkan grid output dan teks Demolish")
	_semak(is_instance_valid(fab) and not fab.is_queued_for_deletion(),
		"B8: Fabricator tidak dirobohkan oleh butang Back")

	fab.call("_tukar_mod_perabot", "scrap")
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "scrap" and panel.visible and out.visible
			and jarak.visible and demo.text == "Back",
		"B9: mod Scrap kekal grid output dan butang Back")
	demo.pressed.emit()
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "craft" and out.visible and demo.text == "Demolish",
		"B10: Back dari Scrap kembali ke Craft")


func _uji_susun_baris_bawah(fab: Node) -> void:
	var menu := fab.get_node("CanvasLayer/Pusat/MenuUI") as Control
	var was_visible: bool = menu.visible
	menu.show()
	fab.call("_tukar_mod_perabot", "repair")
	await get_tree().process_frame
	await get_tree().process_frame
	var header := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/Header") as Control
	var baris := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer") as HBoxContainer
	var aksi := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap") as HBoxContainer
	var pager := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/HalamanResipi") as HBoxContainer
	var tutup := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup") as Button
	var kembali := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish") as Button
	var scrap := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/ButangScrap") as Button
	var sebelum := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/HalamanResipi/ButangSebelum") as Button
	var label := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/HalamanResipi/LabelHalaman") as Label
	var seterusnya := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/HalamanResipi/ButangSeterusnya") as Button
	var repair := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BarisRepairScrap/ButangRepair") as Button
	var senarai := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi") as Control
	var output := fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/BekasKotakOutput") as Control
	var panel := fab.get("_panel_durasi") as Control
	var ada: bool = header != null and baris != null and aksi != null and pager != null \
		and tutup != null and kembali != null and scrap != null and sebelum != null \
		and label != null and seterusnya != null and repair != null and senarai != null \
		and output != null and panel != null
	_semak(ada, "L0: nod baris aksi dan baris bawah Fabricator wujud")
	if not ada:
		if not was_visible:
			menu.hide()
		return
	var r_menu: Rect2 = menu.get_global_rect()
	var r_header: Rect2 = header.get_global_rect()
	var r_baris: Rect2 = baris.get_global_rect()
	var r_aksi: Rect2 = aksi.get_global_rect()
	var r_tutup: Rect2 = tutup.get_global_rect()
	var r_pager: Rect2 = pager.get_global_rect()
	var r_kembali: Rect2 = kembali.get_global_rect()
	var r_scrap: Rect2 = scrap.get_global_rect()
	var r_sebelum: Rect2 = sebelum.get_global_rect()
	var r_label: Rect2 = label.get_global_rect()
	var r_seterusnya: Rect2 = seterusnya.get_global_rect()
	var r_repair: Rect2 = repair.get_global_rect()
	var butang_bawah: Array = []
	for anak in baris.get_children():
		if anak is Button:
			butang_bawah.append(anak)
	_semak(butang_bawah.size() == 2 and butang_bawah[0] == tutup
			and butang_bawah[1] == kembali,
		"L1: baris bawah hanya ada Close dan Back/Demolish")
	var butang_aksi: Array = []
	for anak in aksi.get_children():
		if anak is Button:
			butang_aksi.append(anak)
	_semak(butang_aksi.size() == 2 and butang_aksi[0] == scrap
			and butang_aksi[1] == repair and pager.get_parent() == aksi,
		"L1b: baris baharu ada Scrap dan Repair dengan pager di tengah")
	_semak(absf(r_menu.size.x - 264.0) <= 0.6 and absf(r_menu.size.y - 472.0) <= 0.6,
		"L2: saiz panel Fabricator kekal 264x472 (%s)" % str(r_menu.size))
	var gap_bawah: float = r_kembali.position.x - r_tutup.end.x
	_semak(r_tutup.position.x <= r_menu.position.x + 5.0
			and r_kembali.end.x >= r_menu.end.x - 5.0
			and absf(r_tutup.size.x - r_kembali.size.x) <= 1.1
			and r_tutup.size.x >= 105.0
			and gap_bawah >= 1.0 and gap_bawah <= 5.0,
		"L3: Close dan Demolish/Back lebar penuh bertemu di tengah (lebar %.1f/%.1f, gap %.2f)"
		% [r_tutup.size.x, r_kembali.size.x, gap_bawah])
	_semak(absf(r_pager.get_center().x - r_menu.get_center().x) <= 1.0,
		"L4: pager < halaman > berpusat mendatar dalam baris baharu (%.2f vs %.2f)"
		% [r_pager.get_center().x, r_menu.get_center().x])
	var sebaris: bool = absf(r_scrap.get_center().y - r_pager.get_center().y) <= 0.6 \
		and absf(r_pager.get_center().y - r_repair.get_center().y) <= 0.6
	for r in [r_sebelum, r_label, r_seterusnya]:
		if absf(r.get_center().y - r_pager.get_center().y) > 0.6:
			sebaris = false
	_semak(sebaris, "L5: Scrap, anak panah, page count dan Repair sebaris menegak")
	_semak(r_aksi.end.y <= r_baris.position.y + 0.6
			and absf(r_tutup.get_center().y - r_kembali.get_center().y) <= 0.6,
		"L5b: baris aksi berada di atas baris bawah Close/Back")
	var gap_kiri: float = r_sebelum.position.x - r_scrap.end.x
	var gap_kanan: float = r_repair.position.x - r_seterusnya.end.x
	_semak(gap_kiri >= 0.0 and gap_kiri <= 5.0
			and gap_kanan >= 0.0 and gap_kanan <= 5.0
			and r_sebelum.end.x <= r_label.position.x + 0.6
			and r_label.end.x <= r_seterusnya.position.x + 0.6
			and r_scrap.position.x <= r_menu.position.x + 5.0
			and r_repair.end.x >= r_menu.end.x - 5.0
			and absf(r_scrap.size.x - r_repair.size.x) <= 1.1
			and r_scrap.size.x > 60.0,
		"L6: Scrap/Repair lebar ke tepi panel, gap kecil ke pager (kiri %.2f, kanan %.2f, lebar %.1f/%.1f)"
		% [gap_kiri, gap_kanan, r_scrap.size.x, r_repair.size.x])
	_semak(absf(r_tutup.size.y - 30.0) <= 0.6 and absf(r_kembali.size.y - 30.0) <= 0.6
			and absf(r_scrap.size.y - 20.0) <= 0.6 and absf(r_repair.size.y - 20.0) <= 0.6
			and absf(r_sebelum.size.x - 20.0) <= 0.6 and absf(r_seterusnya.size.x - 20.0) <= 0.6
			and absf(r_sebelum.size.y - 20.0) <= 0.6 and absf(r_seterusnya.size.y - 20.0) <= 0.6
			and absf(float(scrap.get_theme_font_size("font_size")) - 8.0) <= 0.1
			and absf(float(repair.get_theme_font_size("font_size")) - 8.0) <= 0.1
			and absf(float(tutup.get_theme_font_size("font_size")) - 11.0) <= 0.1
			and absf(float(kembali.get_theme_font_size("font_size")) - 11.0) <= 0.1
			and absf(float(label.get_theme_font_size("font_size")) - 7.0) <= 0.1,
		"L7: tinggi butang, saiz pager, teks dan gaya Scrap/Repair, anak panah, page count, Close dan Back kekal")
	_semak(panel.is_visible_in_tree() and panel.get_global_rect().position.y <= r_header.end.y + 4.0
			and panel.size.y > 380.0 and panel.get_global_rect().end.y <= r_aksi.position.y + 0.6,
		"L8: panel Repair naik ke bawah tajuk dan berhenti atas baris aksi (%.1f px)" % panel.size.y)
	fab.call("_tukar_mod_perabot", "craft")
	await get_tree().process_frame
	await get_tree().process_frame
	var r_senarai: Rect2 = senarai.get_global_rect()
	var r_aksi_craft: Rect2 = aksi.get_global_rect()
	var r_output: Rect2 = output.get_global_rect()
	var baris_output: Array = output.get_children()
	var grid_2x5: bool = baris_output.size() == 2
	if grid_2x5:
		for baris_kotak in baris_output:
			if (baris_kotak as Control).get_child_count() != 5:
				grid_2x5 = false
	_semak(senarai.is_visible_in_tree() and senarai.size.y > 262.0
			and r_senarai.end.y <= r_aksi_craft.position.y + 0.6,
		"L9: senarai item Craft guna ruang menegak yang dikosongkan (%.1f px)" % senarai.size.y)
	_semak(output.is_visible_in_tree() and r_aksi_craft.end.y <= r_output.position.y + 0.6
			and grid_2x5,
		"L9b: grid output 2x5 kekal di bawah baris Scrap/< halaman >/Repair")
	fab.call("_tukar_mod_perabot", "scrap")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(panel.is_visible_in_tree() and panel.size.y > 290.0
			and panel.get_global_rect().position.y <= r_header.end.y + 4.0
			and output.is_visible_in_tree()
			and aksi.get_global_rect().end.y <= output.get_global_rect().position.y + 0.6,
		"L10: panel Scrap muat di atas baris aksi dan grid output (%.1f px)" % panel.size.y)
	fab.call("_tukar_mod_perabot", "craft")
	await get_tree().process_frame
	scrap.pressed.emit()
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "scrap",
		"L11: butang Scrap kekal tukar ke tab Scrap")
	repair.pressed.emit()
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "repair",
		"L12: butang Repair kekal tukar ke tab Repair")
	kembali.pressed.emit()
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "craft" and not panel.visible,
		"L13: butang Back kekal kembali ke mod Craft")
	if not was_visible:
		menu.hide()


func _uji_repair_page_dan_baris(fab: Node) -> void:
	_set_inv([_item("item_0044", "Pickaxe", 1, 40)])
	fab.call("_tukar_mod_perabot", "repair")
	var label := fab.get("_label_halaman") as Label
	var prev := fab.get("_butang_sebelum") as Button
	var next := fab.get("_butang_seterusnya") as Button
	_semak((fab.get("_senarai_dur") as Array).size() == 1
			and label != null and label.text == "1/1",
		"P1: 1 item repair -> page count 1/1 (bukan ikut resepi craft)")
	_semak(prev != null and prev.disabled and next != null and next.disabled,
		"P2: anak panah < > mati untuk 1 item repair")
	_semak(_baris_visible(fab) == 1, "P3: hanya 1 baris repair kelihatan untuk 1 item")
	_semak(fab.get("_bekas_output") != null and not (fab.get("_bekas_output") as Control).visible,
		"P4: grid output kekal tersembunyi dalam mod Repair")

	_set_inv([
		_item("item_0044", "Pickaxe", 1, 90), _item("item_0044", "Pickaxe", 1, 80),
		_item("item_0044", "Pickaxe", 1, 70), _item("item_0044", "Pickaxe", 1, 60),
	])
	fab.call("_kemas_kini_ui")
	_semak((fab.get("_senarai_dur") as Array).size() == 4 and _baris_visible(fab) == 4
			and label.text == "1/1",
		"P5: 4 item repair muat 4 baris dalam satu halaman")
	_semak(next.disabled, "P6: anak panah > mati untuk 4 item repair")

	_set_inv([
		_item("item_0044", "Pickaxe", 1, 90), _item("item_0044", "Pickaxe", 1, 80),
		_item("item_0044", "Pickaxe", 1, 70), _item("item_0044", "Pickaxe", 1, 60),
		_item("item_0044", "Pickaxe", 1, 50),
	])
	fab.call("_kemas_kini_ui")
	var halaman_resipi_asal: int = int(fab.get("_halaman_resipi"))
	_semak((fab.get("_senarai_dur") as Array).size() == 5 and label.text == "1/2"
			and not next.disabled and prev.disabled,
		"P7: 5 item repair -> 2 halaman (1/2), anak panah > hidup")
	next.pressed.emit()
	_semak(label.text == "2/2" and prev.disabled == false and next.disabled
			and _baris_visible(fab) == 1,
		"P8: halaman repair 2/2 papar 1 item, anak panah > mati")
	_semak(int(fab.get("_halaman_resipi")) == halaman_resipi_asal
			and str(fab.get("_mod_perabot")) == "repair",
		"P9: tukar halaman repair tidak ubah halaman resepi Craft")
	prev.pressed.emit()
	_semak(label.text == "1/2" and _baris_visible(fab) == 4,
		"P10: anak panah < kembali ke halaman repair 1/2")


func _bahan_kad(fab: Node, nama_kad: String, no: int) -> Dictionary:
	var isi: String = "CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/%s/Baris/Kiri/Bawah/Bahan" % nama_kad
	return {
		"baris": fab.get_node_or_null(isi + "/Bahan%d" % no) as HBoxContainer,
		"ikon": fab.get_node_or_null(isi + "/Bahan%d/IkonBahan%d" % [no, no]) as TextureRect,
		"label": fab.get_node_or_null(isi + "/Bahan%d/BilBahan%d" % [no, no]) as Label,
	}


func _bahan_repair(fab: Node, no: int) -> Dictionary:
	var senarai: Array = fab.get("_baris_durasi")
	if senarai.is_empty():
		return {}
	var wadah: VBoxContainer = (senarai[0] as Dictionary).get("bahan_repair") as VBoxContainer
	if wadah == null:
		return {}
	return {
		"baris": wadah.get_node_or_null("Bahan%d" % no) as HBoxContainer,
		"ikon": wadah.get_node_or_null("Bahan%d/IkonBahan%d" % [no, no]) as TextureRect,
		"label": wadah.get_node_or_null("Bahan%d/BilBahan%d" % [no, no]) as Label,
	}


func _sama_gaya_bahan(craft: Dictionary, repair: Dictionary) -> bool:
	var cb: HBoxContainer = craft.get("baris") as HBoxContainer
	var rb: HBoxContainer = repair.get("baris") as HBoxContainer
	var ci: TextureRect = craft.get("ikon") as TextureRect
	var ri: TextureRect = repair.get("ikon") as TextureRect
	var cl: Label = craft.get("label") as Label
	var rl: Label = repair.get("label") as Label
	if cb == null or rb == null or ci == null or ri == null or cl == null or rl == null:
		return false
	return cb.get_theme_constant("separation") == rb.get_theme_constant("separation") \
		and cb.alignment == rb.alignment \
		and ci.custom_minimum_size == ri.custom_minimum_size \
		and ci.expand_mode == ri.expand_mode \
		and ci.stretch_mode == ri.stretch_mode \
		and ci.texture_filter == ri.texture_filter \
		and ci.size_flags_vertical == ri.size_flags_vertical \
		and ci.mouse_filter == ri.mouse_filter \
		and cl.custom_minimum_size == rl.custom_minimum_size \
		and cl.size_flags_vertical == rl.size_flags_vertical \
		and cl.get_theme_font_size("font_size") == rl.get_theme_font_size("font_size") \
		and cl.horizontal_alignment == rl.horizontal_alignment \
		and cl.mouse_filter == rl.mouse_filter


func _uji_bahan_repair_sama_craft_sp(fab: Node) -> void:
	var out: Array = fab.get("inventori_perabot")
	out.clear()
	fab.call("_kemas_kini_hasil")
	_set_inv([_item("item_0038", "Basic EVA Suit", 1, 50), _item("item_0009", "Steel", 10)])
	fab.set("kuantiti_pilihan", 1)
	fab.call("_tukar_mod_perabot", "craft")
	fab.call("_kemas_kini_ui")
	var c1 := _bahan_kad(fab, "KadAuroraBody", 1)
	var c2 := _bahan_kad(fab, "KadAuroraBody", 2)
	_semak(c1["label"] != null and c1["label"].text == "1/10"
			and c1["label"].get_theme_color("font_color") == WARNA_NORMAL,
		"R1: Craft Steel cukup kekal warna biasa, format perlu/ada 1/10")
	_semak(c2["label"] != null and c2["label"].text == "1/0"
			and c2["label"].get_theme_color("font_color") == WARNA_MERAH,
		"R2: Craft Oxygen tak cukup merah, format perlu/ada 1/0")
	_semak(c1["ikon"] != null and c1["ikon"].texture != null
			and c1["ikon"].texture.resource_path == IKON_STEEL
			and c2["ikon"] != null and c2["ikon"].texture != null
			and c2["ikon"].texture.resource_path == IKON_OKSIGEN,
		"R3: Craft papar ikon Steel dan Oxygen")

	fab.call("_tukar_mod_perabot", "repair")
	var r1 := _bahan_repair(fab, 1)
	var r2 := _bahan_repair(fab, 2)
	var r3 := _bahan_repair(fab, 3)
	var baris0: Dictionary = (fab.get("_baris_durasi") as Array)[0]
	var lbl_bahan: Label = baris0["bahan"] as Label
	var wadah: VBoxContainer = baris0["bahan_repair"] as VBoxContainer
	var btn: Button = baris0["butang"] as Button
	_semak(wadah != null and wadah.visible and not lbl_bahan.visible
			and r1["baris"].visible and r2["baris"].visible and not r3["baris"].visible,
		"R4: Repair papar baris bahan ikon+kiraan, bukan label Need lama")
	_semak(r1["label"] != null and r1["label"].text == "1/10"
			and r1["label"].get_theme_color("font_color") == WARNA_NORMAL,
		"R5: Repair Steel cukup tidak merah, format 1/10")
	_semak(r2["label"] != null and r2["label"].text == "1/0"
			and r2["label"].get_theme_color("font_color") == WARNA_MERAH,
		"R6: Repair Oxygen tak cukup merah, format 1/0")
	_semak(r1["ikon"] != null and r1["ikon"].texture != null
			and r1["ikon"].texture == c1["ikon"].texture
			and r2["ikon"] != null and r2["ikon"].texture != null
			and r2["ikon"].texture == c2["ikon"].texture,
		"R7: Repair guna ikon bahan sama dengan Craft")
	_semak(r1["label"].text == c1["label"].text
			and r1["label"].get_theme_color("font_color") == c1["label"].get_theme_color("font_color")
			and r2["label"].text == c2["label"].text
			and r2["label"].get_theme_color("font_color") == c2["label"].get_theme_color("font_color"),
		"R8: teks dan warna bahan Repair sama dengan Craft")
	_semak(_sama_gaya_bahan(c1, r1) and _sama_gaya_bahan(c2, r2),
		"R9: saiz, font, ikon, jarak dan susunan bahan Repair sama dengan Craft")
	_semak(btn.text == "Repair" and btn.disabled,
		"R10: butang Repair kekal disabled bila bahan tak cukup")

	_set_inv([_item("item_0038", "Basic EVA Suit", 1, 50), _item("item_0009", "Steel", 10),
		_item("item_0011", "Oxygen Can", 2)])
	fab.call("_kemas_kini_ui")
	_semak(r1["label"].text == "1/10" and r2["label"].text == "1/2"
			and r1["label"].get_theme_color("font_color") == WARNA_NORMAL
			and r2["label"].get_theme_color("font_color") == WARNA_NORMAL
			and not btn.disabled,
		"R11: bahan cukup semua tidak merah dan butang Repair aktif")
	fab.call("_tukar_mod_perabot", "craft")
	fab.call("_kemas_kini_ui")
	var c2_cukup := _bahan_kad(fab, "KadAuroraBody", 2)
	_semak(c2_cukup["label"] != null and c2_cukup["label"].text == r2["label"].text
			and c2_cukup["label"].get_theme_color("font_color") == r2["label"].get_theme_color("font_color"),
		"R12: Craft dan Repair sama untuk bahan cukup (1/2 biru biasa)")

	_set_inv([_item("item_0044", "Steel Pickaxe", 1, 50), _item("item_0009", "Steel", 169)])
	fab.set("kuantiti_pilihan", 1)
	fab.call("_tukar_mod_perabot", "craft")
	fab.call("_kemas_kini_ui")
	var c_pick := _bahan_kad(fab, "KadPickaxe", 1)
	fab.call("_tukar_mod_perabot", "repair")
	var r_pick := _bahan_repair(fab, 1)
	var r_pick2 := _bahan_repair(fab, 2)
	_semak(c_pick["label"] != null and c_pick["label"].text == "1/169"
			and r_pick["label"] != null and r_pick["label"].text == "1/169"
			and r_pick["label"].get_theme_color("font_color") == WARNA_NORMAL
			and r_pick["label"].get_theme_color("font_color") == c_pick["label"].get_theme_color("font_color")
			and r_pick["baris"].alignment == c_pick["baris"].alignment
			and r_pick["baris"].alignment == BoxContainer.ALIGNMENT_CENTER
			and r_pick2["baris"] != null and not r_pick2["baris"].visible
			and _sama_gaya_bahan(c_pick, r_pick),
		"R13: satu bahan Repair format 1/169, tidak merah, tengah dan gaya sama Craft")

	_set_inv([_item("drone_ringan", "Mk I Combat Drone", 1, 100)])
	fab.call("_tukar_mod_perabot", "scrap")
	var rs: Dictionary = (fab.get("_baris_durasi") as Array)[0]
	var lbl_s: Label = rs["bahan"] as Label
	var wadah_s: VBoxContainer = rs["bahan_repair"] as VBoxContainer
	_semak(lbl_s.visible and not wadah_s.visible and lbl_s.text.begins_with("Yield: ")
			and (rs["butang"] as Button).text == "Scrap"
			and (rs["butang"] as Button).disabled == false,
		"R14: laluan Scrap kekal label Yield tanpa baris bahan Repair")


func _uji_bahan_repair_sama_craft_mp() -> void:
	var asal_aktif: bool = NetworkManager.aktif
	var asal_mod: bool = NetworkManager.mod_server
	var asal_ready: bool = NetworkManager.is_ready
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	var fab := _buat(FABRICATOR, "FabRepairMP")
	await get_tree().process_frame
	fab.call("_pakai_keadaan", {"resipi": 0, "kuantiti": 1, "sedang": false, "hasil": []})
	var out: Array = fab.get("inventori_perabot")
	out.clear()
	fab.call("_kemas_kini_hasil")
	_set_inv([_item("item_0038", "Basic EVA Suit", 1, 50), _item("item_0009", "Steel", 7)])
	fab.set("kuantiti_pilihan", 1)
	fab.call("_tukar_mod_perabot", "craft")
	fab.call("_kemas_kini_ui")
	var c1 := _bahan_kad(fab, "KadAuroraBody", 1)
	var c2 := _bahan_kad(fab, "KadAuroraBody", 2)
	_semak(c1["label"] != null and c1["label"].text == "1/7"
			and c1["label"].get_theme_color("font_color") == WARNA_NORMAL
			and c2["label"] != null and c2["label"].text == "1/0"
			and c2["label"].get_theme_color("font_color") == WARNA_MERAH,
		"MPR1: MP klien Craft papar Steel 1/7 biasa, Oxygen 1/0 merah")
	fab.call("_tukar_mod_perabot", "repair")
	var r1 := _bahan_repair(fab, 1)
	var r2 := _bahan_repair(fab, 2)
	var btn: Button = ((fab.get("_baris_durasi") as Array)[0] as Dictionary)["butang"] as Button
	_semak(r1["label"] != null and r1["label"].text == c1["label"].text
			and r1["label"].get_theme_color("font_color") == c1["label"].get_theme_color("font_color")
			and r2["label"] != null and r2["label"].text == c2["label"].text
			and r2["label"].get_theme_color("font_color") == c2["label"].get_theme_color("font_color"),
		"MPR2: MP klien Repair sama dengan Craft: Steel cukup biasa, Oxygen tak cukup merah")
	_semak(r1["ikon"] != null and r1["ikon"].texture != null
			and r1["ikon"].texture == c1["ikon"].texture
			and r2["ikon"] != null and r2["ikon"].texture != null
			and r2["ikon"].texture == c2["ikon"].texture
			and _sama_gaya_bahan(c1, r1) and _sama_gaya_bahan(c2, r2),
		"MPR3: MP klien ikon, saiz dan susunan bahan Repair sama dengan Craft")
	_semak(btn.disabled, "MPR3b: MP klien butang Repair disabled bila bahan tak cukup")

	_set_inv([_item("item_0038", "Basic EVA Suit", 1, 50), _item("item_0009", "Steel", 7),
		_item("item_0011", "Oxygen Can", 3)])
	fab.call("_kemas_kini_ui")
	_semak(r1["label"].text == "1/7" and r2["label"].text == "1/3"
			and r1["label"].get_theme_color("font_color") == WARNA_NORMAL
			and r2["label"].get_theme_color("font_color") == WARNA_NORMAL
			and not btn.disabled,
		"MPR4: MP klien bahan cukup semua tidak merah dan Repair aktif")

	_set_inv([_item("item_0044", "Steel Pickaxe", 1, 50), _item("item_0009", "Steel", 169)])
	fab.set("kuantiti_pilihan", 1)
	fab.call("_tukar_mod_perabot", "craft")
	fab.call("_kemas_kini_ui")
	var c_pick := _bahan_kad(fab, "KadPickaxe", 1)
	fab.call("_tukar_mod_perabot", "repair")
	var r_pick := _bahan_repair(fab, 1)
	_semak(c_pick["label"] != null and c_pick["label"].text == "1/169"
			and r_pick["label"] != null and r_pick["label"].text == "1/169"
			and r_pick["label"].get_theme_color("font_color") == WARNA_NORMAL
			and r_pick["baris"].alignment == c_pick["baris"].alignment
			and _sama_gaya_bahan(c_pick, r_pick),
		"MPR5: MP klien satu bahan Repair format 1/169, tidak merah, susunan sama Craft")
	fab.queue_free()
	await get_tree().process_frame
	NetworkManager.aktif = asal_aktif
	NetworkManager.mod_server = asal_mod
	NetworkManager.is_ready = asal_ready


func _uji_scrap_kongsi_dan_page(fab: Node) -> void:
	_set_inv([_item("drone_ringan", "Mk I Combat Drone", 1, 100)])
	var out: Array = fab.get("inventori_perabot")
	out.clear()
	fab.call("_kemas_kini_hasil")
	fab.call("_masukkan_hasil", {
		"id": "item_0001", "nama": "Basic Iron Ore", "ikon": IKON_BESI,
		"scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "kuantiti": 20,
	})
	fab.call("_tukar_mod_perabot", "scrap")
	var label := fab.get("_label_halaman") as Label
	var prev := fab.get("_butang_sebelum") as Button
	var next := fab.get("_butang_seterusnya") as Button
	var grid := fab.get("_bekas_output") as Control
	var hasil_slot: Array = fab.get("_hasil_slot")
	var bil0: Label = hasil_slot[0]["bil"] if not hasil_slot.is_empty() else null
	_semak((fab.get("_senarai_dur") as Array).size() == 1 and label.text == "1/1"
			and prev.disabled and next.disabled,
		"S1: 1 item scrap -> page count 1/1 dan anak panah mati")
	_semak(grid != null and grid.visible and bil0 != null and bil0.text == "20",
		"S2: panel Scrap kekal grid output dengan 20 iron sedia ada")

	fab.call("_mula_dur", 0)
	_semak(not (fab.get("_dur_proses") as Dictionary).is_empty(), "S3: butang Scrap mula proses")
	fab.set("_dur_proses", {"mod": "scrap", "kunci": str((fab.get("_dur_proses") as Dictionary).get("kunci", "")), "masa": 99.0, "entri": (fab.get("_dur_proses") as Dictionary).get("entri", {})})
	fab.call("_proses_dur", 0.0)
	_semak(_jumlah_out(fab, "item_0001") == 25 and _jumlah_out(fab, "drone_ringan") == 0,
		"S4: hasil scrap 5 iron masuk slot output kongsi (20 -> 25)")
	_semak(_jumlah(get_node("/root/InventoryManager").senarai_barang, "drone_ringan") == 0
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, "item_0001") == 0,
		"S5: item scrap dibuang dari beg; hasil tidak masuk beg pemain")
	_semak(bil0 != null and bil0.text == "25",
		"S6: slot output dalam panel Scrap papar 25 iron")

	fab.call("_tukar_mod_perabot", "craft")
	await get_tree().process_frame
	_semak(str(fab.get("_mod_perabot")) == "craft" and bil0 != null and bil0.text == "25"
			and _jumlah_out(fab, "item_0001") == 25,
		"S7: menu Craft nampak slot output sama dengan 25 iron")

	_set_inv([
		_item("drone_ringan", "Mk I Combat Drone", 1, 100), _item("drone_ringan", "Mk I Combat Drone", 1, 90),
		_item("drone_ringan", "Mk I Combat Drone", 1, 80), _item("drone_ringan", "Mk I Combat Drone", 1, 70),
	])
	fab.call("_tukar_mod_perabot", "scrap")
	fab.call("_kemas_kini_ui")
	_semak((fab.get("_senarai_dur") as Array).size() == 4 and label.text == "1/2"
			and _baris_visible(fab) == 3 and not next.disabled,
		"S8: 4 item scrap -> 2 halaman (3 baris sehalaman), page 1/2")
	next.pressed.emit()
	_semak(label.text == "2/2" and _baris_visible(fab) == 1 and next.disabled and not prev.disabled,
		"S9: halaman scrap 2/2 papar 1 item, anak panah > mati")


func _bil_bunyi_siap(ws) -> Array:
	var hasil: Array = []
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("type", "")) == "kesan" \
				and str(m.get("kesan", "")) == "bunyi" and str(m.get("nama", "")) == "dapat_item":
			hasil.append(m)
	return hasil


func _uji_server_mp_scrap_shared() -> void:
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	srv._klien = {1: {"siap": true, "email": "mp.scrap@shootingstar.test", "jenis_sambungan": "ws", "ws": ws}}
	var email := "mp.scrap@shootingstar.test"
	var state: Dictionary = {
		"x": 10.0, "y": 20.0, "hp": 2,
		"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0,
		"jumlah": 0, "unit_selesai": 0, "masa": 0.0, "has_power": true,
		"hasil": [{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": IKON_BESI, "scene_path": "", "kuantiti": 20}],
	}
	srv._fabricator_pemain = [state]
	srv._inventori_klien = {email: [{"id": "drone_ringan", "nama": "Mk I Combat Drone", "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 100}]}
	srv._dur_repair_scrap(1, {"id": "drone_ringan", "durability": 100, "sumber": "pemain", "x": 10.0, "y": 20.0}, "scrap")
	var fab: Dictionary = srv._fabricator_pemain_cari(Vector2(10.0, 20.0))
	var out_n: int = _jumlah(fab.get("hasil", []), "item_0001")
	_semak(out_n == 25 and _jumlah(srv._konteks_inventori_email(email), "drone_ringan") == 0
			and _jumlah(srv._konteks_inventori_email(email), "item_0001") == 0,
		"MP1: server MP masukkan hasil scrap ke slot output kongsi Fabricator (20 -> 25), bukan beg")
	var bunyi_s: Array = _bil_bunyi_siap(ws)
	_semak(bunyi_s.size() == 1 and absf(float(bunyi_s[0].get("vol", 0.0)) + 4.0) < 0.01
			and bool(bunyi_s[0].get("pos", false)) and absf(float(bunyi_s[0].get("x", 0.0)) - 10.0) < 0.01
			and absf(float(bunyi_s[0].get("y", 0.0)) - 20.0) < 0.01,
		"MP1b: server siar dapat_item sekali di posisi Fabricator bila scrap siap")

	# Posisi bukan Fabricator ditolak: item dan output tidak berubah, tiada bunyi.
	srv._inventori_klien = {email: [{"id": "drone_ringan", "nama": "Mk I Combat Drone", "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 100}]}
	fab["hasil"] = [{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": IKON_BESI, "scene_path": "", "kuantiti": 20}]
	ws.mesej.clear()
	srv._dur_repair_scrap(1, {"id": "drone_ringan", "durability": 100, "sumber": "pemain", "x": 99.0, "y": 99.0}, "scrap")
	_semak(_jumlah(fab.get("hasil", []), "item_0001") == 20
			and _jumlah(srv._konteks_inventori_email(email), "drone_ringan") == 1
			and _bil_bunyi_siap(ws).is_empty(),
		"MP2: scrap dari posisi bukan Fabricator ditolak tanpa bunyi")
	srv.free()


func _uji_server_mp_bunyi_siap() -> void:
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	var email := "mp.bunyi.siap@shootingstar.test"
	var state: Dictionary = {
		"x": 10.0, "y": 20.0, "hp": 2,
		"resipi": 0, "kuantiti": 1, "sedang": false, "berhenti": false, "baki": 0,
		"jumlah": 0, "unit_selesai": 0, "masa": 0.0, "has_power": true,
		"hasil": [],
	}
	srv._klien = {1: {"siap": true, "email": email, "jenis_sambungan": "ws", "ws": ws,
		"peralatan_dura": {"backpack": 50}, "equip_rev": 0}}
	srv._fabricator_pemain = [state]
	srv._inventori_klien = {email: [
		{"id": "item_0044", "nama": "Pickaxe", "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 50},
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
	]}
	ws.mesej.clear()
	srv._dur_repair_scrap(1, {"id": "item_0044", "durability": 50, "sumber": "pemain", "x": 10.0, "y": 20.0}, "repair")
	var inv_r: Array = srv._konteks_inventori_email(email)
	var dura_r: int = -1
	for e in inv_r:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0044":
			dura_r = int(e.get("durability", -1))
	var bunyi_r: Array = _bil_bunyi_siap(ws)
	_semak(dura_r == 100 and bunyi_r.size() == 1 and str(bunyi_r[0].get("nama", "")) == "dapat_item",
		"MP3: repair inventori siap pulih 100 dan server siar dapat_item sekali")

	# Repair gagal kerana bahan tiada: tiada bunyi.
	srv._inventori_klien = {email: [
		{"id": "item_0044", "nama": "Pickaxe", "ikon_path": "", "scene_path": "", "kuantiti": 1, "durability": 50},
	]}
	ws.mesej.clear()
	srv._dur_repair_scrap(1, {"id": "item_0044", "durability": 50, "sumber": "pemain", "x": 10.0, "y": 20.0}, "repair")
	_semak(_bil_bunyi_siap(ws).is_empty(), "MP4: repair gagal tiada bunyi dapat_item")

	# Repair peralatan dipakai (Aurora) yang siap: bunyi sekali.
	srv._klien[1]["peralatan_dura"] = {"backpack": 50}
	srv._inventori_klien = {email: [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
		{"id": "item_0046", "nama": "Oxyfuel", "ikon_path": "", "scene_path": "", "kuantiti": 20},
	]}
	ws.mesej.clear()
	srv._dur_repair_scrap(1, {"id": "item_0042", "durability": 50, "sumber": "dipakai", "jenis": "aurora", "slot": "backpack", "x": 10.0, "y": 20.0}, "repair")
	_semak(int((srv._klien[1].get("peralatan_dura", {}) as Dictionary).get("backpack", -1)) == 100
			and _bil_bunyi_siap(ws).size() == 1,
		"MP5: repair equip dipakai siap 100 dan server siar dapat_item sekali")

	# Craft MP: 5 unit main bunyi siap sekali bagi setiap unit (5 siaran).
	srv._inventori_klien = {email: [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon_path": "", "scene_path": "", "kuantiti": 25},
	]}
	srv._fabricator_pemain_aksi(1, {"aksi": "craft", "resipi": 0, "kuantiti": 5, "x": 10.0, "y": 20.0},
		Vector2(10.0, 20.0), state, email)
	_semak(bool(state.get("sedang", false)) and int(state.get("baki", 0)) == 5,
		"MP6: server MP mula batch Fabricator 5 unit")
	ws.mesej.clear()
	var bunyi_c: Array = []
	for i in 5:
		srv._tick_fabricator_pemain(1.6)
		bunyi_c = _bil_bunyi_siap(ws)
		_semak(bunyi_c.size() == i + 1,
			"MP7.%d: unit %d siap siar dapat_item (jumlah %d)" % [i + 1, i + 1, bunyi_c.size()])
	var bunyi_sah: bool = bunyi_c.size() == 5
	for b in bunyi_c:
		if absf(float(b.get("vol", 0.0)) + 4.0) >= 0.01 or not bool(b.get("pos", false)) \
				or absf(float(b.get("x", 0.0)) - 10.0) >= 0.01 \
				or absf(float(b.get("y", 0.0)) - 20.0) >= 0.01:
			bunyi_sah = false
	_semak(not bool(state.get("sedang", false)) and int(state.get("baki", 0)) == 0 and bunyi_sah,
		"MP8: batch Craft 5 unit tamat, server siar dapat_item 5 kali di posisi Fabricator")
	srv._tick_fabricator_pemain(1.0)
	_semak(_bil_bunyi_siap(ws).size() == 5,
		"MP9: tiada bunyi tambahan selepas batch tamat")
	srv.free()


func _pulih_fail() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("_memulihkan", true)
		inv.set("senarai_barang", _simpan_inv)
		inv.set("_memulihkan", false)
	if _sd_inv == null:
		if FileAccess.file_exists(FAIL_INVENTORI):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_INVENTORI))
	else:
		var f := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_sd_inv)
			f.close()


func _jalan() -> void:
	await get_tree().process_frame
	await _uji_butang_fabricator_sahaja()

	var fab := _buat(FABRICATOR, "FabUji")
	await get_tree().process_frame
	await _uji_back_dan_visibiliti(fab)
	await _uji_susun_baris_bawah(fab)
	_uji_repair_page_dan_baris(fab)
	await _uji_scrap_kongsi_dan_page(fab)
	_uji_bahan_repair_sama_craft_sp(fab)
	fab.queue_free()
	await get_tree().process_frame

	await _uji_bahan_repair_sama_craft_mp()
	_uji_server_mp_scrap_shared()
	_uji_server_mp_bunyi_siap()
	_pulih_fail()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
