# ==========================================================
# FAIL: inventory_manager.gd (Versi Paksa Integer / Anti-Float + Auto-Save)
# ==========================================================
extends Node

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

signal inventory_dikemaskini

var senarai_barang : Array = []

## false semasa pulih dari server atau batch: elak beritahu server berulang.
var _memulihkan := false
## Semakan timer makanan (SP sahaja; MP dikira server).
var _masa_semak_tamat: float = 0.0

func _process(delta: float) -> void:
	if has_node("/root/NetworkManager") and NetworkManager.aktif and not NetworkManager.mod_server:
		return
	if senarai_barang.is_empty():
		return
	_masa_semak_tamat += delta
	if _masa_semak_tamat < 0.25:
		return
	_masa_semak_tamat = 0.0
	proses_tamat_makanan()

## Bersihkan cap timer makanan berlebih (SP sahaja). Pulang true jika berubah.
func bersihkan_tamat_makanan(sekarang: float = -1.0) -> bool:
	var berubah := false
	for barang in senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY \
				and StatusPemainRef.bersihkan_tamat_berlebih(barang, sekarang):
			berubah = true
	return berubah

## Simpan semula slot SP aktif selepas data timer lama dibersihkan.
func _simpan_selepas_bersih_tamat() -> void:
	if has_node("/root/NetworkManager") and NetworkManager.aktif:
		return
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		return
	# Data sesi MP tidak boleh masuk ke slot single player.
	if bool(sm.get("sesi_mp")):
		return
	var slot := str(sm.get("slot_aktif"))
	if slot == "" or not sm.has_method("simpan_ke_slot"):
		return
	sm.call("simpan_ke_slot", slot)

## Tukar makanan yang tamat timer kepada Spoiled Food (SP).
func proses_tamat_makanan(sekarang: float = -1.0) -> int:
	var timer_berubah := false
	if not (has_node("/root/NetworkManager") and NetworkManager.aktif):
		timer_berubah = bersihkan_tamat_makanan(sekarang)
	var jumlah: int = StatusPemainRef.proses_tamat_senarai(senarai_barang, sekarang)
	if timer_berubah:
		inventory_dikemaskini.emit()
		_simpan_selepas_bersih_tamat()
	if jumlah <= 0:
		return 0
	_tambah_makanan_basi(jumlah)
	return jumlah

func _tambah_makanan_basi(jumlah: int) -> void:
	if jumlah <= 0:
		return
	for barang in senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == StatusPemainRef.ID_MAKANAN_BASI:
			barang["kuantiti"] = int(barang.get("kuantiti", 0)) + jumlah
			inventory_dikemaskini.emit()
			return
	var ikon = null
	if ResourceLoader.exists(StatusPemainRef.IKON_MAKANAN_BASI):
		ikon = load(StatusPemainRef.IKON_MAKANAN_BASI)
	senarai_barang.append({
		"id": StatusPemainRef.ID_MAKANAN_BASI,
		"nama": StatusPemainRef.NAMA_MAKANAN_BASI,
		"ikon": ikon,
		"ikon_path": StatusPemainRef.IKON_MAKANAN_BASI,
		"scene_path": StatusPemainRef.SCENE_MAKANAN_BASI,
		"kuantiti": jumlah,
	})
	inventory_dikemaskini.emit()

## Cap masa untuk satu keping item yang sedang dipindah (salinan tanpa ubah).
func masa_tamat_untuk(id_barang: String, jumlah: int = 1) -> Array:
	for barang in senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id_barang:
			return StatusPemainRef.salin_tamat(barang, jumlah)
	return []

# Kira berapa banyak satu item ada dalam beg (0 jika tiada)
func bilangan_item(id_barang: String) -> int:
	for barang in senarai_barang:
		if barang.get("id") == id_barang:
			return int(barang.get("kuantiti", 0))
	return 0

func tambah_item(data_barang: Dictionary, senyap: bool = false) -> bool:
	# 1. SEMAK JIKA BARANG SUDAH WUJUD
	for barang in senarai_barang:
		if barang.get("id") == data_barang.get("id"):
			# 🔥 DIPERBAIKI: Paksa guna int() supaya nilai dikunci sebagai nombor bulat
			var kuantiti_semasa = int(barang.get("kuantiti", 1))
			barang["kuantiti"] = kuantiti_semasa + 1
			StatusPemainRef.tambah_tamat(barang, 1, data_barang.get("masa_tamat", []))
			
			# senyap = true: UI dan fail simpanan dikemas kini sekali sahaja di
			# hujung (lihat kemas_kini_selepas_batch), bukan setiap item.
			if not senyap:
				inventory_dikemaskini.emit()
				if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
					NetworkManager.inventori_minta()
				print("Sistem Stacking: Kuantiti ", barang.get("nama"), " bertambah menjadi ", barang["kuantiti"])
			return true
            
	# 2. JIKA BARANG BARU (BELUM ADA DALAM SLOT)
	# 🔥 DIPERBAIKI: Jika data yang dihantar ada float, kita paksa tukar jadi int dulu
	if data_barang.has("kuantiti"):
		data_barang["kuantiti"] = int(data_barang["kuantiti"])
	else:
		data_barang["kuantiti"] = 1
	var jumlah_baharu: int = maxi(int(data_barang["kuantiti"]), 1)
	if StatusPemainRef.adalah_makanan_bertimer(str(data_barang.get("id", ""))):
		StatusPemainRef.tambah_tamat(data_barang, jumlah_baharu, data_barang.get("masa_tamat", []))
	else:
		data_barang.erase("masa_tamat")
	
	senarai_barang.append(data_barang)
	if not senyap:
		inventory_dikemaskini.emit()
		if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
			NetworkManager.inventori_minta()
		print("Sistem: Barang baru dimasukkan ke slot kosong: ", data_barang.get("nama"))
	return true


# Kemas kini UI sekali sahaja selepas banyak tambah_item(senyap = true).
# Tanpa ini, menambah puluhan item serentak membina semula grid berpuluh kali
# (punca fps drop). Simpanan dibuat oleh autosave/manual save sahaja.
func kemas_kini_selepas_batch() -> void:
	inventory_dikemaskini.emit()

func tolak_item(id_barang: String, kuantiti_ditolak: int) -> bool:
	# Mod multiplayer: beg dimiliki server. Jangan tolak tempatan; hantar
	# tindakan buang dan tunggu inventori baharu daripada server.
	if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
		NetworkManager.inventori_buang(id_barang, kuantiti_ditolak)
		return true
	# 1. GUNAKAN GELUNG KE BELAKANG (REVERSE LOOP) UNTUK PEMADAMAN SELAMAT
	for i in range(senarai_barang.size() - 1, -1, -1):
		var barang = senarai_barang[i]
		if barang.get("id") == id_barang:
			# 🔥 DIPERBAIKI: Paksa guna int() untuk operasi penolakan
			var kuantiti_semasa = int(barang.get("kuantiti", 0))
			
			if kuantiti_semasa >= kuantiti_ditolak:
				barang["kuantiti"] = kuantiti_semasa - int(kuantiti_ditolak)
				StatusPemainRef.potong_tamat(barang, int(kuantiti_ditolak))
				print("InventoryManager: ", barang.get("nama"), " ditolak ", kuantiti_ditolak, ". Baki: ", barang["kuantiti"])
				
				# 2. JIKA BARANG HABIS (0), BUANG SLOT TERSEBUT DARI ARRAY
				if barang["kuantiti"] <= 0:
					print("InventoryManager: Slot ", barang.get("nama"), " dikosongkan.")
					senarai_barang.remove_at(i)
				
				inventory_dikemaskini.emit()
				return true
			else:
				print("InventoryManager: Kuantiti tidak cukup untuk ditolak!")
				return false
				
	print("InventoryManager: Ralat! ID ", id_barang, " tiada dalam inventori.")
	return false
