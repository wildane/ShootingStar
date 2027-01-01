# ==========================================================
# FAIL: drop_component.gd (Versi Pembaikan Posisi Skrin)
# ==========================================================
class_name DropComponent
extends Node2D

const SkillRef := preload("res://scene/Skill/Skill.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

@export var drop_scenes: Array[PackedScene] = []
@export var drop_percentages: Array[float] = [50.0, 35.0, 10.0, 5.0]

func _adalah_meteorit() -> bool:
	var p: Node = get_parent()
	while p != null:
		if p.is_in_group("Meteorit") or p.is_in_group("BatuLombong") or p.name.to_lower().contains("meteor") or p.name.to_lower().contains("batu_lombong"):
			return true
		p = p.get_parent()
	return false

func _cari_scene_rare() -> PackedScene:
	for sc in drop_scenes:
		if sc == null:
			continue
		var uji = sc.instantiate()
		if uji == null:
			continue
		var id_uji := str(uji.get("id_barang"))
		uji.free()
		if id_uji == "item_0004":
			return sc
	return null

## Pilih satu scene drop ikut berat `drop_percentages` (logik kongsi SP & MP).
## `roll` >= 0.0 ialah pecahan 0..1 untuk ujian deterministik; < 0.0 guna randf().
static func gulung_scene(drop_scenes: Array, drop_percentages: Array, roll: float = -1.0) -> PackedScene:
	if drop_scenes.is_empty():
		return null
	var total_weight: float = 0.0
	for i in range(drop_scenes.size()):
		total_weight += float(drop_percentages[i]) if i < drop_percentages.size() else 10.0
	if total_weight <= 0.0:
		return drop_scenes[0] as PackedScene
	var baling: float = randf() * total_weight if roll < 0.0 else clampf(roll, 0.0, 1.0) * total_weight
	var current_weight: float = 0.0
	for i in range(drop_scenes.size()):
		current_weight += float(drop_percentages[i]) if i < drop_percentages.size() else 10.0
		if baling <= current_weight:
			return drop_scenes[i] as PackedScene
	return drop_scenes[0] as PackedScene

## Data drop JSON-safe (tanpa objek Texture2D) daripada scene terpilih.
## Dipakai laluan server MP yang berkongsi logik roll dengan singleplayer.
static func data_drop_scene(selected_scene: PackedScene) -> Dictionary:
	if selected_scene == null:
		return {}
	var barang = selected_scene.instantiate()
	if barang == null:
		return {}
	var id_b = barang.get("id_barang")
	var nama_b = barang.get("nama_barang")
	var ikon_b = barang.get("ikon_barang")
	var nama_ikon_path := ""
	if ikon_b is Texture2D:
		var rp: String = (ikon_b as Texture2D).resource_path
		if rp.begins_with("res://") and ResourceLoader.exists(rp):
			nama_ikon_path = rp
	if id_b == null:
		id_b = "item_unknown"
	if nama_b == null:
		nama_b = "Unnamed Item"
	var data := {
		"id": str(id_b),
		"nama": str(nama_b),
		"ikon_path": nama_ikon_path,
		"scene_path": selected_scene.resource_path,
	}
	barang.free()
	return data

func trigger_drop(banyak: int = 1, peluang_rare: float = -1.0, roll_rare: float = -1.0) -> void:
	banyak = maxi(banyak, 1)
	if drop_scenes.is_empty():
		print("DropComponent: GAGAL! Array 'drop_scenes' kosong!")
		return
	var meteorit: bool = _adalah_meteorit()
	if peluang_rare < 0.0 and meteorit:
		peluang_rare = SkillRef.nilai_tempatan("prospecting_rare")
		
	if drop_percentages.size() < drop_scenes.size():
		for i in range(drop_percentages.size(), drop_scenes.size()):
			drop_percentages.append(10.0)

	var selected_scene: PackedScene = gulung_scene(drop_scenes, drop_percentages)
	if selected_scene == null:
		selected_scene = drop_scenes[0]
	if meteorit and peluang_rare > 0.0:
		var rr: float = randf() if roll_rare < 0.0 else clampf(roll_rare, 0.0, 1.0)
		if rr < clampf(peluang_rare, 0.0, 1.0):
			var rare_scene := _cari_scene_rare()
			if rare_scene != null:
				selected_scene = rare_scene
		
	var barang_baru = selected_scene.instantiate() as Node2D
	if not barang_baru: return
	
	barang_baru.global_position = global_position
	# Item jatuh ikut lapisan kawasan pencipta: konsol/husk dalam TheAquaHusk
	# -> ID 1 (bawah bumbung); meteorit/mob luar -> ID 0 (atas bumbung jika
	# dalam footprint).
	barang_baru.set_meta(LapisanRef.META_ID_LAPISAN, LapisanRef.id_pencipta_entiti(self))
	get_tree().current_scene.add_child(barang_baru)
	# Item jatuh ikut resolver z berpusat (ID 0 dalam footprint -> > 50,
	# ID 1 dalam -> < 50) dan terus dikemas kini oleh pengurus z.
	if barang_baru is CanvasItem:
		LapisanRef.daftar_entiti_z(barang_baru as CanvasItem)
		if barang_baru is Node2D:
			LapisanRef.atur_z_pada_posisi(barang_baru as Node2D)
	print("DropComponent: BERJAYA SPAWN -> ", barang_baru.name)
	
	# Ekstrak data teks, gambar ikon, DAN laluan fail .tscn asal
	var id_b = barang_baru.get("id_barang")
	var nama_b = barang_baru.get("nama_barang")
	var ikon_b = barang_baru.get("ikon_barang")
	var path_b = selected_scene.resource_path # Mengunci laluan fail untuk sistem Save Game
	
	if id_b == null: id_b = "item_unknown"
	if nama_b == null: nama_b = "Unnamed Item"
	
	var data_barang = {
		"id": id_b,
		"nama": nama_b,
		"ikon": ikon_b,
		"scene_path": path_b
	}
	
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if inv_manager and inv_manager.has_method("tambah_item"):
		for _i in range(banyak):
			inv_manager.tambah_item(data_barang)
		print("DropComponent: Data berjaya dihantar ke InventoryManager!")
	var sm_skill = get_node_or_null("/root/SkillManager")
	if sm_skill != null and meteorit:
		var id_skill: String = str(id_b)
		if id_skill == "item_0004":
			sm_skill.call("tambah_aksi", "prospect_rare", banyak)
		var kunci_tambahan: String = ""
		if id_skill == "item_0001":
			kunci_tambahan = "iron_ore"
		elif id_skill == "item_0002":
			kunci_tambahan = "meteorite_ice"
		sm_skill.call("tambah_aksi", "mine_ore", banyak, kunci_tambahan)
	
	# --- ANIMASI +1 TERAPUNG, MELEKAT PADA POSISI DUNIA ---
	var pos_dunia: Vector2 = barang_baru.global_position
	var ikon_tex: Texture2D = ikon_b if ikon_b is Texture2D else null
	barang_baru.queue_free()
	var teks_popup := ("+%d %s" % [banyak, str(nama_b)]) if banyak > 1 else ("+1 %s" % str(nama_b))
	tunjuk_popup_terapung(ikon_tex, teks_popup, pos_dunia, self)

# Warna popup: hijau untuk item masuk, merah untuk item ditolak.
const WARNA_POPUP_TAMBAH := Color(0.45, 1.0, 0.55, 1.0)
const WARNA_POPUP_TOLAK := Color(1.0, 0.42, 0.36, 1.0)

# Popup dunia "+N"/"-N" (ikon + teks) yang melekat pada posisi dunia.
# Node mengemas kini kedudukannya setiap frame melalui canvas transform kamera,
# jadi ia ikut kamera dan bergerak naik tanpa di-clamp ke bucu skrin. Bila
# posisi dunia keluar pandangan, popup bergerak keluar skrin; selepas masa
# tamat node dibuang terus dari scene dan tidak boleh dipaparkan semula.
class PopupTerapung extends HBoxContainer:
	const MASA_NAIK: float = 0.7
	const MASA_HIDUP: float = 0.9
	const MASA_MULA_PUDAR: float = 0.2
	const OFFSET_Y_AWAL: float = -14.0
	const JARAK_NAIK: float = 28.0

	var pos_dunia: Vector2 = Vector2.ZERO
	var _umur: float = 0.0
	var _selesai: bool = false

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(true)

	func _process(delta: float) -> void:
		if _selesai:
			return
		_umur += delta
		if _umur >= MASA_HIDUP:
			_akhiri()
			return
		_kemas_kini()

	func _kemas_kini() -> void:
		var viewport := get_viewport()
		if viewport == null:
			return
		var t_gerak: float = clampf(_umur / MASA_NAIK, 0.0, 1.0)
		var e: float = 1.0 - (1.0 - t_gerak) * (1.0 - t_gerak)
		var pos_layar: Vector2 = viewport.get_canvas_transform() * pos_dunia \
			+ Vector2(-size.x * 0.5, OFFSET_Y_AWAL - JARAK_NAIK * e)
		# Jangan clamp: jika objek keluar skrin, popup ikut keluar.
		global_position = pos_layar
		if _umur < MASA_MULA_PUDAR:
			modulate.a = 1.0
		else:
			var p: float = clampf((_umur - MASA_MULA_PUDAR) / MASA_NAIK, 0.0, 1.0)
			modulate.a = (1.0 - p) * (1.0 - p)
		# Walaupun posisi dunia di luar pandangan kamera, kedudukan skrin
		# dibiarkan mengikut transformasi kamera (boleh keluar skrin); tiada
		# clamp ke tepi/bucu. Kawalan panel UI dikekalkan melalui papar().
		LapisanPanelUI.papar(self, true)

	func _akhiri() -> void:
		if _selesai:
			return
		_selesai = true
		set_process(false)
		LapisanPanelUI.lepas_popup(self)
		queue_free()

static func tunjuk_popup_terapung(ikon_tex: Texture2D, teks: String, pos_dunia: Vector2, sumber: Node, warna: Color = WARNA_POPUP_TAMBAH) -> void:
	if not is_instance_valid(sumber):
		return
	var pokok := sumber.get_tree()
	if pokok == null or pokok.current_scene == null:
		return
	var viewport := sumber.get_viewport()
	if viewport == null:
		return

	var canvas = pokok.current_scene.find_child("CanvasLayer", true, false)
	# Saiz popup disamakan dengan iklan "+1 <nama>" di relau smelter:
	# ikon 7px, fon 7, jarak 1px, supaya semua popup "+" seragam.
	var popup := PopupTerapung.new()
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.alignment = BoxContainer.ALIGNMENT_CENTER
	popup.add_theme_constant_override("separation", 1)
	popup.z_index = 100

	if ikon_tex:
		var ikon := TextureRect.new()
		ikon.texture = ikon_tex
		ikon.custom_minimum_size = Vector2(7, 7)
		ikon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ikon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ikon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		popup.add_child(ikon)
	var label := Label.new()
	label.text = teks
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_color_override("font_color", warna)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.09, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_child(label)

	if canvas:
		canvas.add_child(popup)
	else:
		pokok.current_scene.add_child(popup)
	popup.pos_dunia = pos_dunia
	popup.reset_size()
	# Letak serta-merta pada posisi dunia sebenar; tiada frame pertama di (0,0).
	popup._kemas_kini()

# Popup bahan binaan: "+6 Basic Iron Ore" bila dipulangkan, "-6 Basic Iron Ore"
# bila dibayar. Rupa dan saiz sama dengan popup drop smelter.
static func tunjuk_popup_bahan(ikon_tex: Texture2D, banyak: int, nama: String, pos_dunia: Vector2, sumber: Node) -> void:
	if banyak == 0:
		return
	var teks: String = ("+%d %s" if banyak > 0 else "-%d %s") % [absi(banyak), nama]
	var warna: Color = WARNA_POPUP_TAMBAH if banyak > 0 else WARNA_POPUP_TOLAK
	tunjuk_popup_terapung(ikon_tex, teks, pos_dunia, sumber, warna)
