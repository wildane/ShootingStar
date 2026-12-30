# ==========================================================
# FAIL: inventory_manager.gd (Versi Paksa Integer / Anti-Float + Auto-Save)
# ==========================================================
extends Node

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")
const SusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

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

## Tukar makanan yang tamat timer kepada Spoiled Food (SP).
func proses_tamat_makanan(sekarang: float = -1.0) -> int:
	var jumlah: int = StatusPemainRef.proses_tamat_senarai(senarai_barang, sekarang)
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
	var jumlah := 0
	for barang in senarai_barang:
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id_barang:
			jumlah += int(barang.get("kuantiti", 0))
	return jumlah

func tambah_item(data_barang: Dictionary, senyap: bool = false) -> bool:
	var id_masuk := str(data_barang.get("id", ""))
	var nama_rasmi: String = EquipAuroraRef.nama_paparan(id_masuk)
	if nama_rasmi != "":
		data_barang["nama"] = nama_rasmi
	# Equipment/Aurora/dron/weapon: satu item satu slot, tidak stack.
	if not SusunRef.boleh_stack(id_masuk):
		var jumlah_masuk: int = maxi(1, int(data_barang.get("kuantiti", 1)))
		for i in jumlah_masuk:
			var satu: Dictionary = data_barang.duplicate(true)
			satu["kuantiti"] = 1
			satu.erase("masa_tamat")
			DurabilityRef.siapkan(satu)
			if DurabilityRef.ada(id_masuk):
				if i == 0:
					DurabilityRef.pastikan_uid(satu)
				else:
					satu["uid"] = DurabilityRef.uid_baru()
			senarai_barang.append(satu)
		if DurabilityRef.ada(id_masuk):
			DurabilityRef.pastikan_uid_senarai(senarai_barang)
		if not senyap:
			inventory_dikemaskini.emit()
			if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
				NetworkManager.inventori_minta()
			print("Sistem: Barang baharu dimasukkan ke slot kosong: ", data_barang.get("nama"))
		return true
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
	DurabilityRef.pecah_senarai(senarai_barang)
	DurabilityRef.pastikan_uid_senarai(senarai_barang)
	inventory_dikemaskini.emit()

## Cari entri tepat ikut uid ("" jika tiada).
func cari_entri_uid(uid_item: String) -> Dictionary:
	var idx: int = DurabilityRef.cari_indeks_uid(senarai_barang, uid_item)
	if idx >= 0 and typeof(senarai_barang[idx]) == TYPE_DICTIONARY:
		return senarai_barang[idx]
	return {}

## Tolak tepat satu unit mengikut uid salinan (guna laluan MP dengan uid).
func tolak_item_uid(uid_item: String, id_barang: String = "", kuantiti: int = 1) -> bool:
	if uid_item == "":
		return tolak_item(id_barang, kuantiti)
	if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
		NetworkManager.inventori_buang(id_barang, kuantiti, uid_item)
		return true
	if kuantiti <= 0:
		return true
	var idx: int = DurabilityRef.cari_indeks_uid(senarai_barang, uid_item)
	if idx < 0:
		return false
	var barang = senarai_barang[idx]
	if typeof(barang) != TYPE_DICTIONARY:
		return false
	if id_barang != "" and str(barang.get("id", "")) != id_barang:
		return false
	var ada: int = int(barang.get("kuantiti", 0))
	var ambil: int = mini(ada, kuantiti)
	if ambil <= 0:
		return false
	barang["kuantiti"] = ada - ambil
	StatusPemainRef.potong_tamat(barang, ambil)
	if int(barang.get("kuantiti", 0)) <= 0:
		senarai_barang.remove_at(idx)
	inventory_dikemaskini.emit()
	return true

func tolak_item(id_barang: String, kuantiti_ditolak: int) -> bool:
	# Mod multiplayer: beg dimiliki server. Jangan tolak tempatan; hantar
	# tindakan buang dan tunggu inventori baharu daripada server.
	if not _memulihkan and has_node("/root/NetworkManager") and NetworkManager.aktif and NetworkManager.is_ready and not NetworkManager.mod_server:
		NetworkManager.inventori_buang(id_barang, kuantiti_ditolak)
		return true
	if kuantiti_ditolak <= 0:
		return true
	if bilangan_item(id_barang) < kuantiti_ditolak:
		print("InventoryManager: Kuantiti tidak cukup untuk ditolak!")
		return false
	# Tolak merentas beberapa entri (item non-stack disimpan satu unit satu slot).
	var baki: int = kuantiti_ditolak
	for i in range(senarai_barang.size() - 1, -1, -1):
		if baki <= 0:
			break
		var barang = senarai_barang[i]
		if typeof(barang) == TYPE_DICTIONARY and str(barang.get("id", "")) == id_barang:
			var kuantiti_semasa = int(barang.get("kuantiti", 0))
			var ambil: int = mini(kuantiti_semasa, baki)
			if ambil <= 0:
				continue
			barang["kuantiti"] = kuantiti_semasa - ambil
			StatusPemainRef.potong_tamat(barang, ambil)
			baki -= ambil
			if int(barang["kuantiti"]) <= 0:
				senarai_barang.remove_at(i)
	print("InventoryManager: ", id_barang, " ditolak ", kuantiti_ditolak, ". Baki: ", bilangan_item(id_barang))
	inventory_dikemaskini.emit()
	return true
