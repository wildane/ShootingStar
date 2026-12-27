extends Control

const IKON_TENGKORAK: Texture2D = preload("res://scene/ui/cheat_skull.svg")
const JARAK_POPUP_Y := 22.0

## Mod butang (berkitar setiap tekan):
## 0 = OFF, 1 = MATS sahaja, 2 = HP + tenaga beku.
enum Modo { OFF, MATS_SAHAJA, HP_TENAGA_BEKU }

var modo: int = Modo.OFF
## Kunci HP/tenaga sedang dipasang pada pemain.
var _kunci_aktif: bool = false
# id_barang -> jadual drop penuh (Array[PackedScene]).
# Jadual dikumpul daripada setiap DropComponent yang pernah masuk tree,
# jadi cheat tidak bergantung pada musuh yang masih hidup di sebelah item.
var _jadual_drop: Dictionary = {}
# Cache data barang ikut resource_path supaya scene item tidak
# di-instantiate berulang kali setiap kali musuh baru muncul.
var _cache_data: Dictionary = {}
var _status: Label

func _ready() -> void:
	# BUG 23: cheat mode hanya untuk singleplayer. Dalam multiplayer (semua
	# platform), buang nod ini sepenuhnya supaya tiada butang, teks atau kesan
	# cheat yang boleh aktif.
	if NetworkManager.aktif or NetworkManager.mod_server:
		visible = false
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		queue_free()
		return
	# Nod ini diletakkan oleh level_3 dalam HBoxContainer baris bawah kanan
	# bersama butang PETA dan MENU. Saiz tetap supaya butang sebaris.
	custom_minimum_size = Vector2(52.0, 52.0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS

	var susunan := VBoxContainer.new()
	susunan.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	susunan.add_theme_constant_override("separation", 0)
	add_child(susunan)

	var tajuk := Label.new()
	tajuk.text = "CHEAT MODE"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 7)
	tajuk.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	tajuk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susunan.add_child(tajuk)

	var butang := Button.new()
	butang.custom_minimum_size = Vector2(32.0, 32.0)
	butang.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	butang.icon = IKON_TENGKORAK
	butang.expand_icon = true
	butang.flat = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.pressed.connect(_togol)
	susunan.add_child(butang)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 7)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susunan.add_child(_status)
	_kemas_status()
	get_tree().node_added.connect(_on_node_added)
	call_deferred("_imbas_jadual_drop")

func _togol() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if NetworkManager.aktif or NetworkManager.mod_server:
		return
	modo = (modo + 1) % 3
	_kemas_status()
	_kemas_kunci_hp_tenaga()

func _kemas_status() -> void:
	if not is_instance_valid(_status):
		return
	match modo:
		Modo.MATS_SAHAJA:
			_status.text = "MATS"
			_status.add_theme_color_override("font_color", Color(0.3, 1.0, 0.55))
		Modo.HP_TENAGA_BEKU:
			_status.text = "HP+EN"
			_status.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
		_:
			_status.text = "OFF"
			_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))


## Pasang / cabut kunci HP & tenaga ikut mod semasa. Dipanggil setiap frame
## supaya kunci berpindah ke pemain baru (contoh selepas respawn).
func _process(_delta: float) -> void:
	if modo == Modo.HP_TENAGA_BEKU:
		_kemas_kunci_hp_tenaga()


func _kemas_kunci_hp_tenaga() -> void:
	var kunci: bool = modo == Modo.HP_TENAGA_BEKU
	var pemain := get_tree().get_first_node_in_group("Player")
	if not is_instance_valid(pemain):
		return
	var hc: Node = pemain.get_node_or_null("HealthComponent")
	if hc != null and ("kebal" in hc):
		if kunci and not _kunci_aktif:
			# Hidupkan cheat: isi penuh dulu, selepas itu nilainya beku.
			# Multiplayer: HP dimiliki server, jangan tetapkan nilai tempatan.
			if "hp" in hc and "max_hp" in hc and not bool(hc.get("rangkaian")):
				hc.hp = int(hc.max_hp)
		hc.kebal = kunci
	var tenaga: Node = pemain.get_node_or_null("EnergyComponent")
	if tenaga != null and ("tenaga_beku" in tenaga):
		if kunci and not _kunci_aktif and "max_energy" in tenaga and not bool(tenaga.get("rangkaian")):
			tenaga.tenaga = float(tenaga.max_energy)
		tenaga.tenaga_beku = kunci
	# Kapal juga: HP dan tenaga kapal kekal penuh semasa cheat hidup,
	# termasuk semasa pemain berjalan, memandu, kapal cedera atau selepas
	# kapal dibaiki.
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if is_instance_valid(kapal) and kapal.has_method("set_cheat_penuh"):
			kapal.call("set_cheat_penuh", kunci)
	_kunci_aktif = kunci

func _on_node_added(nod: Node) -> void:
	# Jadual drop didaftar walaupun cheat belum dihidupkan.
	if "drop_scenes" in nod:
		_daftar_jadual(nod)
	if modo != Modo.MATS_SAHAJA or not (nod is Area2D) or not (nod is Node2D) or not ("id_barang" in nod):
		return
	# DropComponent queue_free() item itu serta-merta selepas spawn, jadi nod
	# tidak sah lagi bila deferred call berjalan. Ambil data yang perlu sekarang
	# dan hantar nilai ringkas sahaja.
	call_deferred("_ganjar_semua_drop", str(nod.get("id_barang")), (nod as Node2D).global_position)

# Imbas adegan semasa untuk DropComponent yang sudah wujud sebelum cheat
# menyambung isyarat node_added.
func _imbas_jadual_drop() -> void:
	for _cubaan in range(3):
		var adegan_semasa := get_tree().current_scene
		if adegan_semasa != null:
			var menunggu: Array[Node] = [adegan_semasa]
			while not menunggu.is_empty():
				var nod: Node = menunggu.pop_back()
				if "drop_scenes" in nod:
					_daftar_jadual(nod)
				menunggu.append_array(nod.get_children())
			return
		await get_tree().process_frame

func _daftar_jadual(komponen: Node) -> void:
	var jadual: Array[PackedScene] = []
	for adegan: PackedScene in komponen.get("drop_scenes"):
		if adegan != null:
			jadual.append(adegan)
	if jadual.is_empty():
		return
	for adegan in jadual:
		var data := _data_barang(adegan)
		var id := str(data.get("id", ""))
		if id.is_empty() or _jadual_drop.has(id):
			continue
		_jadual_drop[id] = jadual

func _ganjar_semua_drop(id_drop: String, pusat_drop: Vector2) -> void:
	if modo != Modo.MATS_SAHAJA:
		return
	var jadual: Array = _jadual_drop.get(id_drop, [])
	if jadual.is_empty():
		var komponen := _cari_sumber_drop(pusat_drop, id_drop)
		if komponen == null:
			return
		jadual = komponen.get("drop_scenes")
	if jadual.is_empty():
		return
	var inventori := get_node_or_null("/root/InventoryManager")
	if inventori == null or not inventori.has_method("tambah_item"):
		return
	var adegan_semasa := get_tree().current_scene
	if adegan_semasa == null:
		return

	# Item dikredit terus ke inventori, animasi guna popup "+N" yang sama
	# seperti drop biasa (bukan terbang ke butang inventori).
	# Susun menegak supaya popup tidak bertindih bila banyak jenis item keluar.
	var ada_item := false
	var indeks_popup := 0
	for adegan in jadual:
		if modo != Modo.MATS_SAHAJA or not is_instance_valid(inventori):
			break
		if adegan == null:
			continue
		var data := _data_barang(adegan)
		if data.is_empty():
			continue
		var bilangan := 9 if str(data.get("id")) == id_drop else 10
		for _i in range(bilangan):
			inventori.tambah_item(data.duplicate(), true)
		ada_item = true

		var ikon = data.get("ikon")
		var ikon_tekstur: Texture2D = ikon if ikon is Texture2D else null
		var ofset_popup := Vector2(0.0, -indeks_popup * JARAK_POPUP_Y)
		var nama_item := str(data.get("nama", ""))
		var teks_popup: String = "+%d %s" % [bilangan, nama_item] if not nama_item.is_empty() else "+%d" % bilangan
		DropComponent.tunjuk_popup_terapung(ikon_tekstur, teks_popup, pusat_drop + ofset_popup, self)
		indeks_popup += 1

	if ada_item and is_instance_valid(inventori) and inventori.has_method("kemas_kini_selepas_batch"):
		inventori.kemas_kini_selepas_batch()

# Fallback lama: cari DropComponent pada musuh yang masih ada di kedudukan
# item. Hanya digunakan kalau jadual id tersebut belum pernah didaftar.
func _cari_sumber_drop(pusat_drop: Vector2, id_drop: String) -> Node:
	for nama_kumpulan in ["enemy", "enemies"]:
		for musuh in get_tree().get_nodes_in_group(nama_kumpulan):
			if not is_instance_valid(musuh) or not (musuh is Node2D):
				continue
			if musuh.global_position.distance_to(pusat_drop) > 2.0:
				continue
			var komponen := musuh.find_child("DropComponent", true, false)
			if komponen == null or not ("drop_scenes" in komponen):
				continue
			for adegan: PackedScene in komponen.get("drop_scenes"):
				var data := _data_barang(adegan)
				if str(data.get("id", "")) == id_drop:
					return komponen
	return null

func _data_barang(adegan: PackedScene) -> Dictionary:
	if adegan == null:
		return {}
	var kunci := adegan.resource_path
	if not kunci.is_empty() and _cache_data.has(kunci):
		var data_cache: Dictionary = _cache_data[kunci]
		return data_cache.duplicate()
	var contoh := adegan.instantiate()
	if contoh == null or not ("id_barang" in contoh):
		if is_instance_valid(contoh):
			contoh.free()
		return {}
	var data := {
		"id": str(contoh.get("id_barang")),
		"nama": str(contoh.get("nama_barang")),
		"ikon": contoh.get("ikon_barang"),
		"scene_path": adegan.resource_path,
	}
	contoh.free()
	if not kunci.is_empty():
		_cache_data[kunci] = data.duplicate()
	return data
