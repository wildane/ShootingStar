extends Node2D

const RANCANGAN_PERABOT := preload("res://scene/level_3/build_system/RancanganPerabot.gd")
const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")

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
# Sebab penempatan ditolak, untuk mesej ringkas pada panel info.
var sebab_tolak: String = ""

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
		imbas_menggunakan_skala_inspector()
		semak_baki_inventori_dan_update_ui()
		kemas_kini_posisi_ui()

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
	
	# Senarai mentah untuk diproses secara gelung (loop) dalaman sahaja
	var slot_mentah = [
		{"fail": fail_mats_1, "kuantiti": kuantiti_1},
		{"fail": fail_mats_2, "kuantiti": kuantiti_2},
		{"fail": fail_mats_3, "kuantiti": kuantiti_3},
		{"fail": fail_mats_4, "kuantiti": kuantiti_4},
		{"fail": fail_mats_5, "kuantiti": kuantiti_5}
	]
	
	for slot in slot_mentah:
		var path: String = slot["fail"]
		if path.is_empty(): continue # AUTOMATIK: Jika kosong, abaikan terus!
		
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
				baris_ui.modulate = Color(1.0, 0.3, 0.3, 1.0) # MERAH jika tak cukup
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
		teks += sebab_tolak if not sebab_tolak.is_empty() else "Can't place here"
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
	_beritahu_build_manager()

# Preview ini dihapuskan terus bila butang ✓/✗ terapung ditekan (sentuhan).
# BuildManager kena ditamatkan juga, kalau tidak mod_pembinaan kekal true
# dan player tak boleh gerak walaupun bangunan dah diletak atau dibatalkan.
func _beritahu_build_manager() -> void:
	if is_instance_valid(BuildManager):
		BuildManager.tamatkan_pembinaan()

func mod_pembinaan_aktif() -> bool:
	return is_instance_valid(area_penderia)

func putar_90() -> int:
	return JADUAL.putar_preview(self)

func snap_grid() -> void:
	JADUAL.snap_preview(self)

func imbas_menggunakan_skala_inspector() -> void:
	var semua_badan = area_penderia.get_overlapping_bodies()
	var semua_kawasan = area_penderia.get_overlapping_areas()
	var atas_lantai: bool = false
	var kena_halangan: bool = false

	for body in semua_badan:
		if not is_instance_valid(body): continue
		# layer 4 = environment (contoh: meteorit) -> halangan, bukan lantai
		if body.get_collision_layer_value(1) or body.get_collision_layer_value(2) or body.get_collision_layer_value(4):
			kena_halangan = true
			break

	if not kena_halangan:
		for area in semua_kawasan:
			if not is_instance_valid(area): continue
			if area.get_collision_layer_value(1) or area.get_collision_layer_value(2) or area.get_collision_layer_value(4):
				kena_halangan = true
				break

	# SELURUH tapak perabot mesti berada di atas zon bina (layer 3), bukan
	# sekadar bersentuhan di satu bucu.
	if not kena_halangan:
		atas_lantai = ZonBina.semua_dalam_zon_bina(area_penderia)

	# Zon larangan bina (contoh: dalam Space Factory). Sebarang bahagian tapak
	# yang masuk zon sudah cukup untuk menolak. Berlaku untuk SEMUA jenis
	# binaan, bukan solar sahaja.
	var dalam_zon: bool = ZonBinaan.tapak_kena_zon(area_penderia)

	# Rancangan lain yang sudah diletak menghalang tempat ini supaya dua
	# perabot tidak boleh dibina bertindan. Bahan tidak disemak di sini:
	# plan boleh diletak walaupun bahan belum cukup.
	if kena_halangan or dalam_zon or RANCANGAN_PERABOT.bertindih_rancangan_lain(self):
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
		sebab_tolak = "No building inside the factory" if dalam_zon else ""
	elif atas_lantai:
		if sprite: sprite.modulate = Color(0.3, 1.0, 0.3, 0.5)
		boleh_pasang = true
		sebab_tolak = ""
	else:
		sebab_tolak = ""
		if sprite: sprite.modulate = Color(1.0, 0.3, 0.3, 0.5)
		boleh_pasang = false
