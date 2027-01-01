extends Node2D

const RANCANGAN_PERABOT := preload("res://scene/level_3/build_system/RancanganPerabot.gd")
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

@onready var sprite = $Sprite2D
@onready var area_penderia = $Area2D 

# --- SISTEM KEPERLUAN BAHAN (5 SLOT MANUAL - TANPA ARRAY) ---
@export_category("Bahan Keperluan 1")
@export_file("*.tscn") var fail_mats_1: String = ""
@export var kuantiti_1: int = 1

@export_category("Bahan Keperluan 2")
@export_file("*.tscn") var fail_mats_2: String = ""
@export var kuantiti_2: int = 1

@export_category("Bahan Keperluan 3")
@export_file("*.tscn") var fail_mats_3: String = ""
@export var kuantiti_3: int = 1

@export_category("Bahan Keperluan 4")
@export_file("*.tscn") var fail_mats_4: String = ""
@export var kuantiti_4: int = 1

@export_category("Bahan Keperluan 5")
@export_file("*.tscn") var fail_mats_5: String = ""
@export var kuantiti_5: int = 1

@export_category("Struktur Bangunan Sebenar")
@export_file("*.tscn") var fail_bangunan_sebenar_tscn: String = ""

# Nama yang dipaparkan pada hologram preview. Jika dibiarkan kosong,
# nama diambil daripada nama fail bangunan sebenar.
@export var nama_bangunan: String = ""

# Teks ringkas yang dipaparkan dalam kad rancangan.
@export var penerangan_bangunan: String = ""
# Kuasa yang digunakan perabot (W). 0 = tiada kuasa.
@export var keperluan_kuasa: float = 0.0
# Kuasa yang dijana (W) - untuk Solar Panel sahaja.
@export var hasilan_kuasa: float = 0.0

# --- SISTEM BUTANG UI TERAPUNG (EXPORT) ---
@export_category("Tetapan Butang UI")
@export var ikon_confirm: Texture2D
@export var ikon_cancel: Texture2D
@export var saiz_butang: Vector2 = Vector2(40, 40)

var boleh_pasang: bool = false
var ada_cukup_bahan: bool = false
const JARAK_MAKSIMUM: float = 150.0

# Jarak sambungan solar ke inverter. Nilai sebenar dibaca daripada
# SolarModuleActual.jarak_cantuman supaya bulatan sentiasa ikut peraturan
# PowerGrid, bukan nilai bertulis yang boleh terpesong.
const JARAK_SAMBUNGAN_DEFAULT: float = 150.0
# Toleransi sentuh antara panel, sama dengan PowerGrid.TOLERAN_SENTUH_SOLAR.
const TOLERAN_SENTUH_SOLAR: float = 6.0

var _jarak_sambungan: float = JARAK_SAMBUNGAN_DEFAULT

# jarak_cantuman pada preview supaya PowerGrid mengira preview dengan peraturan
# yang sama seperti panel sebenar.
var jarak_cantuman: float = JARAK_SAMBUNGAN_DEFAULT

# Hasil semakan: true bila panel ini akan bersambung kuasa (dalam julat
# inverter atau bersentuh panel lain yang bersambung).
var _ada_sambungan: bool = false
# Inverter yang akan membekalkan kuasa kepada panel ini (null bila tiada).
var _inverter_penyambung: Node2D = null

# --- ELEMEN UI DI BAWAH HOLOGRAM ---
var bekas_ui_utama: VBoxContainer                     
var bekas_semua_keperluan: VBoxContainer              
var bekas_butang: HBoxContainer                       

var butang_confirm: TextureButton
var butang_cancel: TextureButton

# Struktur data tempatan untuk simpan info bahan yang diisi sahaja
var data_mats_terekstrak: Array[Dictionary] = []

# Panel detail bawah kiri (sama seperti yang inventory guna)
var label_info: Label = null
var teks_info_ditulis: String = ""
var ui_inventori: CanvasItem = null

# Kad maklumat + mod rancangan selepas preview diletak (lihat RancanganPerabot.gd).
var rancangan = null

func _ready() -> void:
	z_index = 100 
	JADUAL.sedia_preview(self)
	if sprite:
		sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)

	if area_penderia:
		area_penderia.monitoring = true
		# monitorable mesti kekal true: jika dimatikan, Godot tidak mendaftarkan
		# area ini untuk pengesanan badan dan get_overlapping_bodies() sentiasa
		# kosong, jadi preview boleh diletak bertindan dengan perabot siap.
		area_penderia.monitorable = true
		
	ekstrak_info_bahan_manual()
	_jarak_sambungan = _baca_jarak_sambungan()
	jarak_cantuman = _jarak_sambungan
	_sediakan_label_info()
	semak_baki_inventori_dan_update_ui()
	
	if has_node("/root/InventoryManager"):
		get_node("/root/InventoryManager").inventory_dikemaskini.connect(semak_baki_inventori_dan_update_ui)

	rancangan = RANCANGAN_PERABOT.new()
	rancangan.name = "RancanganPerabot"
	add_child(rancangan)

func _physics_process(_delta: float) -> void:
	# Rancangan sudah diletak: preview kekal hijau, tiada imbasan fizik lagi.
	if rancangan != null and rancangan.aktif:
		return
	if mod_pembinaan_aktif():
		JADUAL.snap_preview(self)
		_semak_sambungan_kuasa()
		imbas_menggunakan_skala_inspector()
		semak_baki_inventori_dan_update_ui()
		kemas_kini_posisi_ui()
		queue_redraw()

func mod_pembinaan_aktif() -> bool:
	return is_instance_valid(area_penderia)

func putar_90() -> int:
	return JADUAL.putar_preview(self)

func snap_grid() -> void:
	JADUAL.snap_preview(self)

func _draw() -> void:
	# Rancangan kekal tanpa bulatan bantuan.
	if rancangan != null and rancangan.aktif:
		return

	var skala: float = maxf(0.001, global_scale.abs().x)

	# Satu bulatan untuk setiap inverter dalam level. Inverter yang akan
	# menyambung panel ini dilukis lebih terang.
	for inv in get_tree().get_nodes_in_group("PowerInverter"):
		if not (inv is Node2D) or not is_instance_valid(inv):
			continue
		var jejari: float = PowerGridRef._radius_solar_inverter(self, inv) / skala
		var warna := Color(0.35, 0.75, 1.0, 0.35)
		var tebal := 2.0 / skala
		if inv == _inverter_penyambung:
			warna = Color(0.1, 0.6, 1.0, 0.9)
			tebal = 3.0 / skala
		draw_arc(
			to_local((inv as Node2D).global_position),
			jejari,
			0.0, TAU, 96, warna, tebal, true
		)

	# Kotak = kawasan sentuh panel jiran. Biru = sudah bersambung,
	# merah = belum bersambung.
	var warna_kotak := Color(0.35, 0.75, 1.0, 0.45) if _ada_sambungan else Color(1.0, 0.35, 0.35, 0.6)
	var saiz: Vector2 = _rect_tapak().size
	draw_rect(
		Rect2(-saiz * 0.5, saiz).grow(TOLERAN_SENTUH_SOLAR),
		warna_kotak, false, 1.5
	)

# Baca jarak_cantuman daripada scene panel sebenar supaya nilai sentiasa sama.
func _baca_jarak_sambungan() -> float:
	if fail_bangunan_sebenar_tscn.is_empty():
		return JARAK_SAMBUNGAN_DEFAULT
	var adegan = load(fail_bangunan_sebenar_tscn)
	if adegan == null:
		return JARAK_SAMBUNGAN_DEFAULT
	var nod = adegan.instantiate()
	var jarak: float = JARAK_SAMBUNGAN_DEFAULT
	if nod != null and "jarak_cantuman" in nod:
		jarak = float(nod.jarak_cantuman)
	if nod != null:
		nod.free()
	return jarak

# Preview bersama semua panel siap, dikumpulkan dengan peraturan yang sama
# seperti PowerGrid (panel bersentuhan = satu rangkaian).
func _kumpulan_saya() -> Array:
	var semua: Array = [self]
	for nod in get_tree().get_nodes_in_group("SolarModule"):
		if nod is Node2D and is_instance_valid(nod) and nod != self:
			semua.append(nod)
	for kumpulan in PowerGridRef._kumpulan_solar(semua):
		if kumpulan.has(self):
			return kumpulan
	return [self]

# Semak sama ada panel ini akan bersambung kuasa. Panel di dalam julat
# inverter bersambung; panel bersentuh panel lain ikut bersambung melalui
# rantaian. Hasilnya menentukan warna hologram.
func _semak_sambungan_kuasa() -> void:
	_ada_sambungan = false
	_inverter_penyambung = null
	if get_tree() == null:
		return
	var jarak_terbaik := INF
	for panel in _kumpulan_saya():
		if not (panel is Node2D):
			continue
		for inv in get_tree().get_nodes_in_group("PowerInverter"):
			if not (inv is Node2D) or not is_instance_valid(inv):
				continue
			var jejari: float = PowerGridRef._radius_solar_inverter(panel, inv)
			var dsq: float = (panel as Node2D).global_position.distance_squared_to((inv as Node2D).global_position)
			if dsq > jejari * jejari:
				continue
			_ada_sambungan = true
			if dsq < jarak_terbaik:
				jarak_terbaik = dsq
				_inverter_penyambung = inv

func _nama_bangunan_untuk_ui() -> String:
	var nama = nama_bangunan.strip_edges()
	if not nama.is_empty():
		return nama

	if fail_bangunan_sebenar_tscn.is_empty():
		return ""

	# Fallback: "SolarModuleActual.tscn" -> "Solar Module"
	nama = fail_bangunan_sebenar_tscn.get_file().get_basename()
	nama = nama.replace("_Actual", "").replace("Actual", "").replace("_Preview", "").replace("Preview", "")

	var hasil = ""
	for i in nama.length():
		var huruf = nama[i]
		if i > 0 and huruf == huruf.to_upper() and huruf != huruf.to_lower() and nama[i - 1] == nama[i - 1].to_lower():
			hasil += " "
		hasil += huruf

	return hasil.strip_edges()

func ekstrak_info_bahan_manual() -> void:
	data_mats_terekstrak.clear()
	
	var slot_mentah = [
		{"fail": fail_mats_1, "kuantiti": kuantiti_1},
		{"fail": fail_mats_2, "kuantiti": kuantiti_2},
		{"fail": fail_mats_3, "kuantiti": kuantiti_3},
		{"fail": fail_mats_4, "kuantiti": kuantiti_4},
		{"fail": fail_mats_5, "kuantiti": kuantiti_5}
	]
	
	for slot in slot_mentah:
		var path: String = slot["fail"]
		if path.is_empty(): continue
		
		var id_mat = ""
		var nama_mat = ""
		var ikon_mat : Texture2D = null
		
		var item_scene = load(path)
		if item_scene:
			var item_instance = item_scene.instantiate()
			if "id_barang" in item_instance: id_mat = item_instance.id_barang
			if "nama_barang" in item_instance: nama_mat = item_instance.nama_barang
			else: nama_mat = path.get_file().get_basename().capitalize()
			if "ikon_barang" in item_instance: ikon_mat = item_instance.ikon_barang
			item_instance.queue_free()
			
		data_mats_terekstrak.append({
			"id": id_mat,
			"nama": nama_mat,
			"ikon": ikon_mat,
			"scene_path": path,
			"diperlukan": slot["kuantiti"]
		})

func semak_baki_inventori_dan_update_ui() -> void:
	if not is_instance_valid(bekas_ui_utama) or not sprite: return
	
	var semua_bahan_cukup = true
	var inv_list = []
	
	if has_node("/root/InventoryManager"):
		inv_list = get_node("/root/InventoryManager").senarai_barang

	for data in data_mats_terekstrak:
		var kuantiti_dalam_inventori = 0
		for barang in inv_list:
			if barang.get("id") == data["id"]:
				kuantiti_dalam_inventori = barang.get("kuantiti", 0)
				break
					
		var baris_ui = bekas_semua_keperluan.get_node_or_null(data["id"])
		if baris_ui:
			var lbl = baris_ui.get_child(1) as Label
			if lbl:
				lbl.text = data["nama"] + " (" + str(int(kuantiti_dalam_inventori)) + "/" + str(int(data["diperlukan"])) + ")"
			
			if kuantiti_dalam_inventori < data["diperlukan"]:
				baris_ui.modulate = Color(1.0, 0.3, 0.3, 1.0)
				semua_bahan_cukup = false
			else:
				baris_ui.modulate = Color(1.0, 1.0, 1.0, 1.0)
				
	ada_cukup_bahan = semua_bahan_cukup

	# Bahan tidak menghalang letak rancangan: ✓ aktif selagi tempat sah.
	# Bahan hanya disemak dalam kad bila pemain dekat dan tekan Build.
	butang_confirm.disabled = not boleh_pasang
	butang_confirm.modulate = Color(1.0, 1.0, 1.0, 1.0) if boleh_pasang else Color(0.5, 0.5, 0.5, 0.5)

	_kemas_kini_info_binaan()

func _sediakan_label_info() -> void:
	var adegan = get_tree().current_scene
	if adegan == null:
		return
	label_info = adegan.find_child("InfoText", true, false) as Label
	ui_inventori = adegan.find_child("Inventory", true, false) as CanvasItem

func _kemas_kini_info_binaan() -> void:
	if not is_instance_valid(label_info) or not is_instance_valid(ui_inventori):
		_sediakan_label_info()
	if not is_instance_valid(label_info):
		return

	# Jangan timpa detail inventory bila inventory sedang dibuka
	if is_instance_valid(ui_inventori) and ui_inventori.visible:
		return

	var inv_list = []
	if has_node("/root/InventoryManager"):
		inv_list = get_node("/root/InventoryManager").senarai_barang

	var teks: String = "Name: " + _nama_bangunan_untuk_ui() + "\n"
	for data in data_mats_terekstrak:
		var ada: int = 0
		for barang in inv_list:
			if barang.get("id") == data["id"]:
				ada = int(barang.get("kuantiti", 0))
				break
		teks += str(data["nama"]) + " " + str(ada) + "/" + str(int(data["diperlukan"])) + "\n"

	if not boleh_pasang:
		teks += "Can't place here"
	elif not _ada_sambungan:
		teks += "No power connection"
	elif ada_cukup_bahan:
		teks += "Tap to place plan"
	else:
		teks += "Tap to place plan (materials missing)"

	if teks != label_info.text:
		label_info.text = teks
	teks_info_ditulis = teks

func _exit_tree() -> void:
	# Kosongkan panel detail bila preview tamat, tapi jangan ganggu teks inventory
	if is_instance_valid(label_info) and label_info.text == teks_info_ditulis:
		label_info.text = ""

func kemas_kini_posisi_ui() -> void:
	if not is_instance_valid(bekas_ui_utama) or not is_instance_valid(sprite) or not sprite.texture: return
	
	var saiz_ui_sebenar = bekas_ui_utama.get_combined_minimum_size()
	var saiz_gambar = sprite.get_rect().size * sprite.scale
	
	if sprite.centered:
		bekas_ui_utama.position = Vector2(-saiz_ui_sebenar.x / 2, (saiz_gambar.y / 2) + 15)
	else:
		bekas_ui_utama.position = Vector2((saiz_gambar.x / 2) - (saiz_ui_sebenar.x / 2), saiz_gambar.y + 15)

# ✓ = letak RANCANGAN (hijau). Bahan belum ditolak di sini; bahan hanya
# ditolak bila pemain dekat dan tekan Build dalam kad.
func _on_butang_confirm_pressed() -> void:
	if not boleh_pasang:
		return
	if is_instance_valid(BuildManager):
		BuildManager.cuba_bina()
	elif rancangan != null:
		rancangan.mulakan()

func _on_butang_cancel_pressed() -> void:
	queue_free()
	# Preview hilang sendiri: tamatkan mod bina supaya player boleh gerak.
	if is_instance_valid(BuildManager):
		BuildManager.tamatkan_pembinaan()

# Tapak (footprint) modul dalam koordinat dunia, diambil daripada bentuk
# kolider preview supaya semakan struktur guna saiz sebenar.
func _rect_tapak() -> Rect2:
	if is_instance_valid(area_penderia):
		for anak in area_penderia.get_children():
			if anak is CollisionShape2D and anak.shape is RectangleShape2D:
				var saiz: Vector2 = (anak.shape as RectangleShape2D).size * anak.global_scale
				return Rect2(global_position - saiz * 0.5, saiz)
	return Rect2(global_position - Vector2(9, 17), Vector2(18, 34))

func imbas_menggunakan_skala_inspector() -> void:
	# ==========================================
	# SEMAK JARAK PLAYER (WAJIB HAD 150PX)
	# ==========================================
	var player_terlalu_jauh: bool = true
	
	var senarai_player = get_tree().get_nodes_in_group("Player")
	
	if not senarai_player.is_empty():
		var player_node = senarai_player[0] as Node2D
		if is_instance_valid(player_node):
			var jarak_ke_player = global_position.distance_to(player_node.global_position)
			
			if jarak_ke_player <= JARAK_MAKSIMUM:
				player_terlalu_jauh = false

	if player_terlalu_jauh:
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
		return

	# ==========================================
	# SEMAKAN: BANGUNAN LUAR HANYA DI PERMUKAAN KOSONG
	# Solar Module tidak boleh diletak di atas struktur binaan pemain
	# (lantai/dinding/pintu), termasuk yang masih berstatus rancangan.
	# ==========================================
	var grid = get_tree().get_first_node_in_group("BuildGrid")
	if is_instance_valid(grid) and grid.has_method("ada_struktur_di_kawasan"):
		if grid.ada_struktur_di_kawasan(_rect_tapak()):
			if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
			boleh_pasang = false
			return

	# Zon larangan bina (contoh: dalam Space Factory). Sebarang bahagian tapak
	# yang masuk zon sudah cukup untuk menolak panel solar.
	if ZonBinaan.tapak_kena_zon(area_penderia):
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
		return

	# Rancangan perabot lain (termasuk panel solar lain) menghalang tempat ini.
	if RANCANGAN_PERABOT.bertindih_rancangan_lain(self):
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
		return

	# ==========================================
	# SEMAKAN: BERTINDIH ATAS OBJEK LAIN
	# ==========================================
	var semua_badan = area_penderia.get_overlapping_bodies()
	var semua_kawasan = area_penderia.get_overlapping_areas()

	var kena_zon_disekat: bool = false

	for body in semua_badan:
		if not is_instance_valid(body): continue
		# layer 4 = environment (meteorit) juga dianggap halangan
		if body.get_collision_layer_value(1) or body.get_collision_layer_value(2) or body.get_collision_layer_value(3) or body.get_collision_layer_value(4):
			kena_zon_disekat = true
			break

	if not kena_zon_disekat:
		for area in semua_kawasan:
			if not is_instance_valid(area): continue
			if area.get_collision_layer_value(1) or area.get_collision_layer_value(2) or area.get_collision_layer_value(3) or area.get_collision_layer_value(4):
				kena_zon_disekat = true
				break

	# ==========================================
	# KEPUTUSAN MUTLAK WARNA HOLOGRAM
	# ==========================================
	# Biru = akan bersambung kuasa (julat inverter atau sentuh panel lain).
	# Merah = tidak bersambung, atau tempat tidak sah.
	if kena_zon_disekat:
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
	elif _ada_sambungan:
		if sprite: sprite.modulate = Color(0.3, 0.7, 1.0, 0.5)
		boleh_pasang = true
	else:
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = true
