extends Node

signal semua_data_siap_di_load

const BAR_HP_STRUKTUR := preload("res://scene/level_3/build_system/BarHpStruktur.gd")
const KESAN_RETAK_STRUKTUR := preload("res://scene/level_3/build_system/KesanRetak.gd")
# Untuk kumpulan plan yang masih berdiri (plan perabot belum dibina).
const RANCANGAN_PERABOT := preload("res://scene/level_3/build_system/RancanganPerabot.gd")
const JADUAL_PERABOT := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const ItemDibuangRef := preload("res://scene/Item/ItemDibuang.gd")
const ProfilPemainRef := preload("res://scene/ui/ProfilPemain.gd")

# Simpanan berbilang slot: setiap slot satu fail JSON dalam user://saves/.
# Nama dan masa setiap slot disimpan dalam katalog supaya boleh ditukar nama
# atau dipadam dari halaman Muat Simpanan.
const DIREKTORI_SAVE = "user://saves"
const KATALOG_PATH = "user://saves/katalog.json"
const LALUAN_LAMA = "user://savegame.json"

# Slot autosave berputar; ditulis bila game di-minimize (app pause/focus out).
const SLOT_AUTOSAVE = ["autosave1", "autosave2", "autosave3"]

# Versi format fail simpanan. Naikkan bila kandungan game dibuang/ditukar
# dan save lama perlu dibersihkan dalam _migrasi_data_simpanan().
const VERSI_SIMPANAN: int = 1

# Slot yang sedang dimainkan ("" = permainan baharu, belum ada slot).
var slot_aktif: String = ""

# True selepas sesi multiplayer bermula, sehingga permainan single player
# dimulakan semula. Menghalang data MP ditulis ke slot save SP.
var sesi_mp: bool = false

# Data pemain terakhir yang dibaca dari fail (posisi, HP, tenaga).
var data_player: Dictionary = {}
# Pilihan player creation SP untuk New Game yang menunggu pemain di-spawn.
var profil_penciptaan: Dictionary = {}

# Permainan baharu SP: Drill/Pickaxe sudah diletak dalam inventori dan perlu
# di-equip ke tangan pada spawn pertama sahaja (bukan load/respawn/MP).
var _alat_permulaan_menunggu: bool = false
const ID_ALAT_PERMULAAN: Array = [EquipSenjataRef.ID_GERUDI, EquipSenjataRef.ID_KAPAK]

func _ready() -> void:
	_sediakan_direktori()
	_migrasi_simpanan_lama()

# Jarak minimum antara dua autosave (saat). Android kadangkala menghantar
# NOTIFICATION_APPLICATION_PAUSED dua kali untuk satu minimize; had ini
# menghalang dua slot autosave daripada ditulis dengan keadaan yang sama.
const JARAK_AUTOSAVE_MIN := 2.0

var _masa_autosave_terakhir: float = -1000.0

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		semak_dan_auto_save()

# Autosave hanya dalam level permainan (bukan menu), dan tidak berulang terlalu rapat.
func semak_dan_auto_save():
	var scene_utama = Engine.get_main_loop().current_scene
	if not scene_utama or scene_utama.scene_file_path.get_file() != "level_3.tscn":
		return
	var kini := Time.get_ticks_msec() / 1000.0
	if kini - _masa_autosave_terakhir < JARAK_AUTOSAVE_MIN:
		return
	_masa_autosave_terakhir = kini
	save_autosave()

# ==========================================
# MASA TEMPATAN UNTUK CAP MASA
# ==========================================
# Simpanan menyimpan unix time (UTC). Untuk paparan, tambah bias zon waktu
# peranti supaya jam yang ditunjuk sama dengan jam telefon (format 24 jam).
func _bias_zohn_saat() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

func format_masa(masa: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(masa) + _bias_zohn_saat())
	return "%02d/%02d/%04d %02d:%02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute, d.second]

# ==========================================
# SIMPANAN BERBILANG SLOT
# ==========================================
func _sediakan_direktori() -> void:
	if not DirAccess.dir_exists_absolute(DIREKTORI_SAVE):
		DirAccess.make_dir_recursive_absolute(DIREKTORI_SAVE)

func _laluan_slot(id: String) -> String:
	return DIREKTORI_SAVE.path_join("data_%s.json" % id)

# Salinan sah terakhir slot, dipakai kalau fail utama rosak.
func _laluan_backup(id: String) -> String:
	return _laluan_slot(id) + ".bak"

func _baca_katalog() -> Dictionary:
	if not FileAccess.file_exists(KATALOG_PATH):
		return {}
	var file := FileAccess.open(KATALOG_PATH, FileAccess.READ)
	if file == null:
		return {}
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data

func _tulis_katalog(katalog: Dictionary) -> void:
	var file := FileAccess.open(KATALOG_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(katalog, "\t"))
		file.close()

# Semua slot, paling baharu dahulu (ikut masa simpanan terakhir).
func senarai_slot() -> Array:
	var hasil: Array = []
	if not DirAccess.dir_exists_absolute(DIREKTORI_SAVE):
		return hasil
	var katalog := _baca_katalog()
	var dir := DirAccess.open(DIREKTORI_SAVE)
	if dir == null:
		return hasil
	dir.list_dir_begin()
	var nama_fail := dir.get_next()
	while nama_fail != "":
		if not dir.current_is_dir() and nama_fail.begins_with("data_") and nama_fail.ends_with(".json"):
			var id := nama_fail.substr(5, nama_fail.length() - 10)
			var meta: Dictionary = katalog.get(id, {})
			var laluan := _laluan_slot(id)
			hasil.append({
				"id": id,
				"nama": str(meta.get("nama", "Save %s" % id)),
				"masa": float(meta.get("masa", FileAccess.get_modified_time(laluan))),
			})
		nama_fail = dir.get_next()
	dir.list_dir_end()
	hasil.sort_custom(func(a, b): return float(a["masa"]) > float(b["masa"]))
	return hasil

func ada_simpanan() -> bool:
	return not senarai_slot().is_empty()

func slot_terbaru() -> String:
	var senarai := senarai_slot()
	if senarai.is_empty():
		return ""
	return str(senarai[0]["id"])

func nama_slot(id: String) -> String:
	for slot in senarai_slot():
		if str(slot["id"]) == id:
			return str(slot["nama"])
	return id

func cipta_slot_baru(nama: String = "") -> String:
	var katalog := _baca_katalog()
	var asas := "s%d" % int(Time.get_unix_time_from_system())
	var id := asas
	var nombor := 2
	while FileAccess.file_exists(_laluan_slot(id)) or katalog.has(id):
		id = "%s_%d" % [asas, nombor]
		nombor += 1
	var nama_akhir := nama.strip_edges()
	if nama_akhir == "":
		nama_akhir = "Save %d" % (senarai_slot().size() + 1)
	katalog[id] = {"nama": nama_akhir, "masa": Time.get_unix_time_from_system()}
	_tulis_katalog(katalog)
	return id

func tukar_nama_slot(id: String, nama_baru: String) -> void:
	var nama := nama_baru.strip_edges()
	if nama == "":
		return
	var katalog := _baca_katalog()
	var meta: Dictionary = katalog.get(id, {})
	meta["nama"] = nama
	if not meta.has("masa"):
		meta["masa"] = float(FileAccess.get_modified_time(_laluan_slot(id)))
	katalog[id] = meta
	_tulis_katalog(katalog)

func hapus_slot(id: String) -> void:
	if FileAccess.file_exists(_laluan_slot(id)):
		DirAccess.remove_absolute(_laluan_slot(id))
	var katalog := _baca_katalog()
	if katalog.has(id):
		katalog.erase(id)
		_tulis_katalog(katalog)
	if slot_aktif == id:
		slot_aktif = ""

# Permainan baharu: lupakan slot lama dan kosongkan inventori.
# `profil` = pilihan player creation SP; kosong mengekalkan tingkah laku lama.
func mula_permainan_baru(profil: Dictionary = {}) -> void:
	sesi_mp = false
	slot_aktif = ""
	data_player = {}
	profil_penciptaan = ProfilPemainRef.normalisasi(profil) if not profil.is_empty() else {}
	_alat_permulaan_menunggu = true
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if has_node("/root/SkillManager"):
		SkillManager.reset()
	if inv_manager:
		inv_manager.senarai_barang.clear()
		# Permainan baharu: beri set Aurora (5 bahagian) untuk ujian Equipment.
		for item_aurora in EquipAuroraRef.data_semua_item():
			inv_manager.senarai_barang.append(item_aurora)
		# Permainan baharu SP: Drill dan Pickaxe masuk inventori dahulu; spawn
		# pertama akan equip ke tangan ikut peraturan Right Hand -> Left Hand.
		for id_alat in ID_ALAT_PERMULAAN:
			inv_manager.senarai_barang.append(EquipSenjataRef.data_lalai(str(id_alat)))
		inv_manager.inventory_dikemaskini.emit()
	# Permainan baharu bermula tanpa threat/serangan balas.
	StorThreat.reset()
	# Permainan baharu juga bermakna tutorial bermula dari langkah pertama.
	Tutorial.reset()

## Tanda mula sesi multiplayer dan kosongkan state SP dalam autoload. Fail
## save single player tidak disentuh.
func mula_sesi_mp() -> void:
	sesi_mp = true
	# Skill MP datang daripada server (skill_sync / profil karakter). Jangan
	# reset SkillManager di sini supaya data rasmi server tidak dipadam.
	_kosongkan_state_sesi(false)

## Bersihkan inventory, slot_aktif dan data_player selepas keluar multiplayer.
## Fail save single player tidak disentuh.
func bersihkan_sesi_mp() -> void:
	sesi_mp = true
	_kosongkan_state_sesi(true)

func _kosongkan_state_sesi(reset_skill: bool = true) -> void:
	slot_aktif = ""
	data_player = {}
	profil_penciptaan = {}
	_alat_permulaan_menunggu = false
	if reset_skill and has_node("/root/SkillManager"):
		SkillManager.reset()
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if inv_manager:
		inv_manager.senarai_barang.clear()
		inv_manager.inventory_dikemaskini.emit()

# Pilih slot untuk dimuatkan oleh scene seterusnya (level_3 panggil load_game).
func tetapkan_slot(id: String) -> void:
	sesi_mp = false
	data_player = {}
	profil_penciptaan = {}
	_alat_permulaan_menunggu = false
	slot_aktif = id
	if has_node("/root/SkillManager"):
		SkillManager.reset()
	# Buang sisa inventori sesi sebelumnya; load_game akan isi semula dari slot.
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if inv_manager:
		inv_manager.senarai_barang.clear()
		inv_manager.inventory_dikemaskini.emit()

func _kemas_kini_masa_slot(id: String, nama_lalai: String = "") -> void:
	var katalog := _baca_katalog()
	var meta: Dictionary = katalog.get(id, {})
	if not meta.has("nama"):
		meta["nama"] = nama_lalai if nama_lalai != "" else "Save %s" % id
	meta["masa"] = Time.get_unix_time_from_system()
	katalog[id] = meta
	_tulis_katalog(katalog)

# Pindahkan fail simpanan tunggal versi lama ke slot pertama.
func _migrasi_simpanan_lama() -> void:
	if not FileAccess.file_exists(LALUAN_LAMA):
		return
	if not senarai_slot().is_empty():
		# Sudah ada slot baharu: fail lama tidak dipakai lagi.
		DirAccess.remove_absolute(LALUAN_LAMA)
		return
	var id := "lama"
	var laluan := _laluan_slot(id)
	DirAccess.rename_absolute(LALUAN_LAMA, laluan)
	var katalog := _baca_katalog()
	katalog[id] = {"nama": "Legacy Save", "masa": float(FileAccess.get_modified_time(laluan))}
	_tulis_katalog(katalog)
	print("[Save] Simpanan versi lama dipindahkan ke slot 'lama'.")

func _kumpul_data_state() -> Dictionary:
	var scene_utama = Engine.get_main_loop().current_scene
	if not scene_utama or "menu" in scene_utama.name.to_lower():
		return {}

	# Struktur JSON menggabungkan data perabot, inventori, dan SEMUA jenis spawner
	var data_keseluruhan = {
		"versi_simpanan": VERSI_SIMPANAN,
		"inventory_items": [], 
		"placed_objects": [],
		"plans": [],
		"bags": [],
		"spawner_data": {}
	}
	
	# 1. Simpan Data Inventori
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if inv_manager:
		for barang: Dictionary in inv_manager.senarai_barang:
			var ikon_path := str(barang.get("ikon_path", ""))
			var ikon = barang.get("ikon", null)
			if ikon_path == "" and ikon is Texture2D:
				ikon_path = (ikon as Texture2D).resource_path
			elif ikon_path == "" and typeof(ikon) == TYPE_STRING:
				ikon_path = str(ikon)
			if GunUpgradeRef.adalah_gun(barang):
				ikon_path = GunUpgradeRef.laluan_ikon(barang)
			if ItemDibuangRef.dibuang(str(barang.get("id", ""))):
				continue
			var entri_inv := {
				"id": str(barang.get("id", "")),
				"nama": str(barang.get("nama", "")),
				"ikon_path": ikon_path,
				"scene_path": str(barang.get("scene_path", "")),
				"kuantiti": barang.get("kuantiti", 1),
			}
			if barang.has("masa_tamat"):
				entri_inv["masa_tamat"] = barang.get("masa_tamat")
			if DurabilityRef.ada(str(barang.get("id", ""))):
				entri_inv["durability"] = DurabilityRef.nilai(barang)
				entri_inv["uid"] = DurabilityRef.pastikan_uid(barang)
			if str(barang.get("id", "")) == "item_0043":
				if bool(barang.get("lamp", false)):
					entri_inv["lamp"] = true
				var lvl_upg: int = clampi(int(barang.get("upgrade_dura", 0)), 0, 5)
				if lvl_upg > 0:
					entri_inv["upgrade_dura"] = lvl_upg
			if barang.has("shield_damage"):
				entri_inv["shield_damage"] = float(barang.get("shield_damage", 0.0))
			data_keseluruhan["inventory_items"].append(entri_inv)

	# 1b. Simpan data pemain: kedudukan, HP dan tenaga.
	var pemain := get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(pemain):
		var data_pemain := {
			"pos_x": pemain.global_position.x,
			"pos_y": pemain.global_position.y
		}
		var hp_pemain = pemain.get_node_or_null("HealthComponent")
		if hp_pemain != null:
			data_pemain["hp"] = hp_pemain.get("hp")
		var tenaga_pemain = pemain.get_node_or_null("EnergyComponent")
		if tenaga_pemain != null:
			data_pemain["tenaga"] = tenaga_pemain.get("tenaga")
		var status_pemain = pemain.get_node_or_null("StatusPemain")
		if status_pemain != null:
			data_pemain["hunger"] = float(status_pemain.get("hunger"))
			data_pemain["thirsty"] = float(status_pemain.get("thirsty"))
			data_pemain["oxygen"] = float(status_pemain.get("oxygen"))
			data_pemain["baki_oxygen"] = float(status_pemain.get("_baki_oxygen"))
		data_pemain["aurora_dipasang"] = EquipAuroraRef.mask_aktif(pemain)
		# Simpan semua item equipment yang sedang dipakai {slot: id_item}
		# supaya kekal dipakai selepas relog (bukan kembali ke dalam bag).
		data_pemain["peralatan"] = EquipAuroraRef.slot_items(pemain)
		data_pemain["peralatan_dura"] = EquipAuroraRef.dura_map(pemain)
		data_pemain["peralatan_uid"] = EquipAuroraRef.uid_map(pemain)
		data_pemain["tool_weapon"] = EquipSenjataRef.slot_items(pemain)
		data_pemain["tool_weapon_data"] = EquipSenjataRef.data_untuk_simpan(pemain)
		data_pemain["tool_weapon_uid"] = EquipSenjataRef.uid_map(pemain)
		data_pemain["equip_dipindah"] = true
		data_pemain["kepala"] = EquipAuroraRef.kepala(pemain)
		# Pilihan player creation (jantina, warna kulit/rambut, gaya, nama).
		var profil_pemain: Dictionary = ProfilPemainRef.baca_meta(pemain)
		for k_profil in profil_pemain.keys():
			data_pemain[k_profil] = profil_pemain[k_profil]
		# Skill SP disimpan ikut slot save (save lama tanpa skill -> default).
		if has_node("/root/SkillManager"):
			data_pemain["skill"] = SkillManager.data_simpan()
		# State pemain (BaseState / AngkasaState) supaya kawalan dan visual
		# sama seperti sebelum keluar.
		var state_machine = pemain.get_node_or_null("StateMachine")
		if state_machine != null:
			var state_semasa = state_machine.get("state_sekarang")
			if state_semasa is Node:
				data_pemain["state"] = str((state_semasa as Node).name)
		# Status dalam kapal: simpan kapal mana yang sedang dipandu supaya load
		# boleh pulangkan pemain ke dalam kapal yang sama.
		var kapal_dipandu := _kapal_dipandu_pemain(pemain)
		if kapal_dipandu != null:
			data_pemain["dalam_kapal"] = true
			data_pemain["kapal_nama"] = str(kapal_dipandu.name)
			data_pemain["kapal_scene"] = str(kapal_dipandu.scene_file_path)
		data_keseluruhan["player_data"] = data_pemain

	# 1c. Rancangan perabot (plan hijau) yang masih berdiri dan belum dibina.
	# Plan ialah preview yang kekal di dunia tanpa SaveComponent, jadi ia mesti
	# disimpan berasingan supaya load boleh meletakkannya semula.
	for nod in get_tree().get_nodes_in_group(RANCANGAN_PERABOT.KUMPULAN_RANCANGAN):
		if not (nod is Node2D) or not nod.is_inside_tree():
			continue
		var laluan_preview := str(nod.scene_file_path)
		if laluan_preview == "":
			continue
		var nod_dunia := nod as Node2D
		data_keseluruhan["plans"].append({
			"scene_path": laluan_preview,
			"pos_x": nod_dunia.global_position.x,
			"pos_y": nod_dunia.global_position.y,
			"rotation": JADUAL_PERABOT.rotasi_preview(nod_dunia),
		})

	# 1d. Part 14: beg barang yang belum despawn (posisi, kandungan, baki masa).
	for nod_beg in get_tree().get_nodes_in_group("BegBarang"):
		if nod_beg is Node2D and is_instance_valid(nod_beg) and nod_beg.has_method("ke_data"):
			data_keseluruhan["bags"].append(nod_beg.call("ke_data"))

	# 2. Simpan Semua Objek Menggunakan SaveComponent
	var y_sort_node = scene_utama.get_node_or_null("Y_Sort_Container")
	if y_sort_node:
		for nod in y_sort_node.get_children():
			if nod is Node2D and nod.has_node("SaveComponent"):
				var data_objek = nod.get_node("SaveComponent").get_data()
				data_objek["node_name"] = nod.name
				data_keseluruhan["placed_objects"].append(data_objek)

	# 2b. Simpan tile grid binaan pangkalan (lantai, dinding, pintu).
	var grid_bina := get_tree().get_first_node_in_group("BuildGrid")
	if grid_bina != null and grid_bina.has_method("dapatkan_data_save"):
		data_keseluruhan["build_grid"] = grid_bina.call("dapatkan_data_save")

	# 2c. Snapshot threat + baki pemasa serangan balas pada masa simpan ini.
	# Tanpa ini, load slot lama akan guna nilai cakera terkini (contoh: selepas
	# gelombang selesai) dan pemasa yang disimpan hilang.
	data_keseluruhan["threat"] = StorThreat.data_simpanan()

	# 2d. Raider gelombang serangan balas yang masih hidup. Tiada spawner yang
	# memulihkan mereka, jadi posisi dan HP disimpan bersama slot ini.
	var serangan_balas = scene_utama.get_node_or_null("SeranganBalas")
	if serangan_balas != null and serangan_balas.has_method("dapatkan_data_save"):
		data_keseluruhan["raider"] = serangan_balas.call("dapatkan_data_save")

	# 3. KEMAS KINI MUTLAK: Mencari MobSpawner DAN MeteoriteSpawner secara automatik
	if scene_utama:
		var semua_node = scene_utama.find_children("*", "Node2D", true, false)
		for node in semua_node:
			if node.has_method("dapatkan_data_save") and "spawner_id" in node:
				data_keseluruhan["spawner_data"][node.spawner_id] = node.dapatkan_data_save()

	return data_keseluruhan

# ==========================================
# SIMPAN MANUAL (OVERWRITE) DAN AUTOSAVE 1-2-3
# ==========================================
## Hanya sesi single player yang boleh tulis ke slot SP. Sesi MP yang sudah
## putus masih ditanda sesi_mp sehingga SP dimulakan semula.
func _boleh_simpan_sp() -> bool:
	return not NetworkManager.aktif and not sesi_mp

# Butang SIMPAN: tulis semula slot aktif. Slot baharu dicipta hanya kalau
# permainan ini belum ada slot langsung (permainan baru yang belum disimpan).
func save_game() -> bool:
	# Multiplayer tidak guna slot save single player.
	if not _boleh_simpan_sp():
		return false
	# Slot autosave tidak ditimpa oleh simpan manual: sesi yang dimulakan dari
	# autosave akan dapat slot simpanan sendiri.
	if slot_aktif == "" or SLOT_AUTOSAVE.has(slot_aktif):
		slot_aktif = cipta_slot_baru()
	var data := _kumpul_data_state()
	if data.is_empty():
		return false
	return _tulis_data_ke_slot(slot_aktif, data)

# Autosave: dipanggil bila game di-minimize (app pause / focus out).
# Slot dipilih ikut masa: slot kosong dahulu (1 -> 2 -> 3), kemudian slot
# dengan simpanan paling lama ditulis semula supaya 3 slot sentiasa berputar.
func save_autosave() -> bool:
	# Multiplayer tidak guna slot save single player.
	if not _boleh_simpan_sp():
		return false
	var id := _slot_autosave_berikut()
	var data := _kumpul_data_state()
	if data.is_empty():
		return false
	var nama_lalai := "Autosave %d" % (SLOT_AUTOSAVE.find(id) + 1)
	var berjaya := _tulis_data_ke_slot(id, data, nama_lalai)
	if berjaya:
		print("[Save] Autosave disimpan ke ", id)
	return berjaya

# Simpan manual ke slot tertentu (dipilih dalam panel SAVE dalam game).
func simpan_ke_slot(id: String) -> bool:
	# Multiplayer tidak guna slot save single player.
	if not _boleh_simpan_sp():
		return false
	var data := _kumpul_data_state()
	if data.is_empty():
		return false
	if not _tulis_data_ke_slot(id, data):
		return false
	slot_aktif = id
	return true

# Simpan ke slot baharu (butang New Save). Pulangkan id slot, "" kalau gagal.
func simpan_slot_baru(nama: String = "") -> String:
	# Multiplayer tidak guna slot save single player.
	if not _boleh_simpan_sp():
		return ""
	var id := cipta_slot_baru(nama)
	if not simpan_ke_slot(id):
		return ""
	return id

func _slot_autosave_berikut() -> String:
	var katalog := _baca_katalog()
	var paling_lama: String = SLOT_AUTOSAVE[0]
	var masa_paling_lama := INF
	for id in SLOT_AUTOSAVE:
		if not FileAccess.file_exists(_laluan_slot(id)):
			return id
		var meta: Dictionary = katalog.get(id, {})
		var masa := float(meta.get("masa", FileAccess.get_modified_time(_laluan_slot(id))))
		if masa < masa_paling_lama:
			masa_paling_lama = masa
			paling_lama = id
	return paling_lama

func _tulis_data_ke_slot(id: String, data: Dictionary, nama_lalai: String = "") -> bool:
	if not _tulis_fail_slot(id, data):
		return false
	_kemas_kini_masa_slot(id, nama_lalai)
	return true

# Tulis JSON slot secara atomik: fail sementara -> backup fail lama (.bak) ->
# ganti fail utama. Fail asal kekal sah sehingga tulisan baharu lengkap, jadi
# app yang dibunuh semasa menyimpan tidak merosakkan save. buat_backup=false
# dipakai bila memulihkan fail utama daripada .bak (jangan timpa backup baik
# dengan fail yang rosak).
func _tulis_fail_slot(id: String, data: Dictionary, buat_backup: bool = true) -> bool:
	if id == "":
		return false
	_sediakan_direktori()
	var laluan := _laluan_slot(id)
	var sementara := laluan + ".tmp"
	var file := FileAccess.open(sementara, FileAccess.WRITE)
	if file == null:
		push_warning("[Save] Gagal buka fail sementara untuk slot %s" % id)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	var ralat_tulis := file.get_error()
	file.close()
	if ralat_tulis != OK:
		push_warning("[Save] Gagal tulis slot %s (ralat %d)" % [id, ralat_tulis])
		DirAccess.remove_absolute(sementara)
		return false
	if buat_backup and FileAccess.file_exists(laluan):
		# Satu backup sahaja: simpanan sah terakhir sebelum ditimpa.
		DirAccess.remove_absolute(_laluan_backup(id))
		if DirAccess.copy_absolute(laluan, _laluan_backup(id)) != OK:
			push_warning("[Save] Gagal buat backup slot %s" % id)
	if DirAccess.rename_absolute(sementara, laluan) != OK:
		push_warning("[Save] Gagal ganti fail slot %s" % id)
		DirAccess.remove_absolute(sementara)
		return false
	return true

# Baca satu fail slot. Kamus kosong = fail tiada atau JSON rosak.
func _baca_fail_slot(laluan: String) -> Dictionary:
	if not FileAccess.file_exists(laluan):
		return {}
	var file := FileAccess.open(laluan, FileAccess.READ)
	if file == null:
		return {}
	var teks := file.get_as_text()
	file.close()
	# Guna JSON.new() supaya fail rosak tidak mencetak ralat enjin: ia keadaan
	# yang dijangka dan dikendalikan (cuba .bak / main permainan baharu).
	var json := JSON.new()
	if json.parse(teks) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data

func load_game(scene_aktif: Node = null):
	# Buang data pemain lama supaya fail tanpa player_data tidak guna nilai basi.
	data_player = {}
	# Tiada slot aktif = permainan baharu: mula tanpa data simpanan.
	if slot_aktif == "":
		semua_data_siap_di_load.emit()
		return

	var saved_data := _baca_fail_slot(_laluan_slot(slot_aktif))
	if saved_data.is_empty():
		# Fail utama rosak/hilang: cuba backup terakhir yang sah.
		saved_data = _baca_fail_slot(_laluan_backup(slot_aktif))
		if saved_data.is_empty():
			semua_data_siap_di_load.emit()
			return
		print("[Save] Simpanan %s rosak; dipulihkan dari fail .bak" % slot_aktif)
		_tulis_fail_slot(slot_aktif, saved_data, false)

	# Data pemain dipakai semasa spawn (lihat posisi_awal_player / pakai_data_player).
	data_player = saved_data.get("player_data", {})
	# Save lama: Space Suit sudah dibuang; buang medan equipped lama dengan selamat.
	# Migrasi format lama (versi_simpanan): data yang scene-nya sudah tiada
	# dibuang secara eksplisit, dan fail slot ditulis semula sekali sahaja.
	var _ubah_save: bool = _migrasi_data_simpanan(saved_data)
	if ItemDibuangRef.bersih_kunci(data_player, ["suit_dipasang", "suit_dura"]):
		_ubah_save = true
	var inventori_bersih: Array = saved_data.get("inventory_items", [])
	var objek_bersih: Array = saved_data.get("placed_objects", [])
	if ItemDibuangRef.bersih_senarai(inventori_bersih):
		_ubah_save = true
	for _data_beg_bersih in saved_data.get("bags", []):
		if typeof(_data_beg_bersih) == TYPE_DICTIONARY:
			if ItemDibuangRef.bersih_senarai(_data_beg_bersih.get("simpanan", [])):
				_ubah_save = true
	if _ubah_save:
		_tulis_fail_slot(slot_aktif, saved_data)

	var scene_utama = scene_aktif if scene_aktif != null else Engine.get_main_loop().current_scene
	
	# 1. Muat Semula Data Inventori
	var inv_manager = get_node_or_null("/root/InventoryManager")
	if inv_manager:
		inv_manager.senarai_barang.clear()
		for item in inventori_bersih:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var path := str(item.get("scene_path", ""))
			var id_d := str(item.get("id", ""))
			if ItemDibuangRef.dibuang(id_d):
				continue
			var nama_d := str(item.get("nama", ""))
			var ikon_path := str(item.get("ikon_path", ""))
			var ikon_d: Texture2D = null
			if path != "" and ResourceLoader.exists(path):
				var scene_item := load(path) as PackedScene
				var hantu = scene_item.instantiate() if scene_item != null else null
				if hantu != null:
					if "id_barang" in hantu: id_d = str(hantu.id_barang)
					if "nama_barang" in hantu: nama_d = str(hantu.nama_barang)
					if "ikon_barang" in hantu: ikon_d = hantu.ikon_barang as Texture2D
					hantu.queue_free()
			if id_d == "" and path != "":
				id_d = path.get_file().get_basename()
			if id_d == "":
				continue
			var nama_aurora: String = EquipAuroraRef.nama_paparan(id_d)
			if nama_aurora != "":
				nama_d = nama_aurora
			if nama_d == "":
				nama_d = "Item Tanpa Nama"
			if ikon_path != "" and ResourceLoader.exists(ikon_path):
				var tex_ikon := load(ikon_path) as Texture2D
				if tex_ikon != null:
					ikon_d = tex_ikon
			if ikon_d == null:
				var skrip_net = load("res://NetworkManager.gd")
				if skrip_net != null:
					ikon_d = skrip_net.ikon_item({"id": id_d, "ikon_path": ikon_path, "scene_path": path})

			var entri_muat := {
				"id": id_d, "nama": nama_d, "ikon": ikon_d, "ikon_path": ikon_path,
				"scene_path": path, "kuantiti": item.get("kuantiti", 1),
			}
			if DurabilityRef.ada(str(id_d)):
				var maks_muat: int = DurabilityRef.maks({"id": id_d})
				if id_d == "item_0043":
					if bool(item.get("lamp", false)):
						entri_muat["lamp"] = true
					var lvl_muat: int = clampi(int(item.get("upgrade_dura", 0)), 0, 5)
					if lvl_muat > 0:
						entri_muat["upgrade_dura"] = lvl_muat
					maks_muat = 100 + lvl_muat * 10
				entri_muat["durability"] = clampi(int(item.get("durability", 100)), 0, maks_muat)
				var uid_muat := str(item.get("uid", "")).strip_edges()
				if uid_muat != "" and uid_muat != "<null>":
					entri_muat["uid"] = uid_muat
				if id_d == GunUpgradeRef.ID_GUN:
					var laluan_gun: String = GunUpgradeRef.laluan_ikon(entri_muat)
					entri_muat["ikon_path"] = laluan_gun
					if ResourceLoader.exists(laluan_gun):
						var tex_gun = load(laluan_gun)
						if tex_gun is Texture2D:
							entri_muat["ikon"] = tex_gun as Texture2D
			if item.has("shield_damage"):
				entri_muat["shield_damage"] = float(item.get("shield_damage", 0.0))
			var SPR_muat = load("res://scene/astro/StatusPemain.gd")
			if SPR_muat != null and SPR_muat.adalah_makanan_bertimer(str(id_d)):
				SPR_muat.tambah_tamat(entri_muat, int(entri_muat["kuantiti"]), item.get("masa_tamat", []))
			inv_manager.senarai_barang.append(entri_muat)
		DurabilityRef.pecah_senarai(inv_manager.senarai_barang)
		DurabilityRef.pastikan_uid_senarai(inv_manager.senarai_barang)
		inv_manager.inventory_dikemaskini.emit()

	# 2. Muat Semula Objek Dunia Terus dari Senarai Rata
	var y_sort_node = scene_utama.get_node_or_null("Y_Sort_Container") if scene_utama else null
	if y_sort_node:
		for data in objek_bersih:
			var path_fail = data.get("scene_path", "")
			var obj_instance = (load(path_fail) as PackedScene).instantiate() as Node2D
			obj_instance.name = data.get("node_name", "PlacedObject")
			obj_instance.global_position = Vector2(data.get("pos_x", 0.0), data.get("pos_y", 0.0))
			obj_instance.scene_file_path = path_fail
			y_sort_node.add_child(obj_instance)
			# Orientasi perabot: save lama tiada kunci rotation -> guna lalai 0.
			if data.has("rotation") and not JADUAL_PERABOT.kunci_actual_daripada_nod(obj_instance).is_empty():
				JADUAL_PERABOT.guna_putaran(obj_instance, int(data.get("rotation", 0)))
			# Pulihkan HP/tenaga objek selepas _ready.
			_pakai_data_objek(obj_instance, data)

	# 2b. Bina semula tile grid (lantai, dinding, pintu) dari simpanan.
	var grid_bina := get_tree().get_first_node_in_group("BuildGrid")
	if grid_bina != null and grid_bina.has_method("muat_data_save"):
		grid_bina.call("muat_data_save", saved_data.get("build_grid", {}))

	# 2b2. Pulihkan rancangan perabot (plan) yang masih berdiri. Plan kembali
	# sebagai preview hijau di tempat asal, bukan perabot siap: bahan masih
	# belum ditolak, jadi pemain boleh terus tekan Build bila dekat.
	if y_sort_node:
		_pulihkan_rancangan(y_sort_node, saved_data.get("plans", []))

	# 2b-2. Part 14: pulihkan beg barang SP dalam slot ini.
	if scene_utama != null and saved_data.has("bags"):
		var _Beg = load("res://scene/level_3/build_system/beg/BegBarang.gd")
		if _Beg != null:
			var ibu_beg: Node = y_sort_node if y_sort_node != null else scene_utama
			for data_beg in saved_data.get("bags", []):
				if typeof(data_beg) == TYPE_DICTIONARY:
					_Beg.dari_data(ibu_beg, data_beg)

	# 2c. Pulihkan threat + baki pemasa serangan balas milik slot ini.
	if saved_data.has("threat"):
		var data_threat = saved_data.get("threat", {})
		if data_threat is Dictionary:
			StorThreat.pakai_data_simpanan(data_threat)

	# 2d. Pulihkan raider gelombang yang masih hidup semasa simpan dibuat.
	if saved_data.has("raider") and scene_utama != null:
		var serangan_balas = scene_utama.get_node_or_null("SeranganBalas")
		if serangan_balas != null and serangan_balas.has_method("muat_data_save"):
			serangan_balas.call("muat_data_save", saved_data.get("raider", {}))

	# 3. KEMAS KINI MUTLAK: Mengagihkan semula data kedudukan kepada MobSpawner dan MeteoriteSpawner
	if scene_utama and saved_data.has("spawner_data"):
		var data_spawners = saved_data["spawner_data"]
		
		var semua_node = scene_utama.find_children("*", "Node2D", true, false)
		for node in semua_node:
			if "spawner_id" in node and data_spawners.has(node.spawner_id):
				if node.has_method("muat_data_save"):
					node.muat_data_save(data_spawners[node.spawner_id])

	# 4. Kalau pemain sudah wujud, pulihkan posisi/HP/tenaga terus.
	var pemain_sedia := get_tree().get_first_node_in_group("Player") as Node2D
	if is_instance_valid(pemain_sedia):
		pakai_data_player(pemain_sedia)

	semua_data_siap_di_load.emit()

# ==========================================
# DATA PEMAIN (posisi, HP, tenaga)
# ==========================================
# Posisi spawn pemain: guna data simpanan kalau ada, kalau tidak nilai lalai.
func posisi_awal_player(nilai_lalai: Vector2) -> Vector2:
	if data_player.is_empty():
		return nilai_lalai
	return Vector2(
		float(data_player.get("pos_x", nilai_lalai.x)),
		float(data_player.get("pos_y", nilai_lalai.y))
	)


# Pakai data pemain yang disimpan pada player yang baru di-spawn.
func pakai_data_player(pemain: Node2D) -> void:
	if not is_instance_valid(pemain):
		return
	# Tanda model inventori baharu SEBELUM sebarang equip/migrasi: isyarat
	# inventory_dikemaskini (HUD/panel) tidak boleh memadam equipment yang baru
	# dipulihkan atau dipasang sebagai slot hantu.
	pemain.set_meta("equip_dipindah", true)
	if data_player.is_empty():
		pakai_profil_penciptaan(pemain)
		_pakai_alat_permulaan(pemain)
		return
	if data_player.has("pos_x") and data_player.has("pos_y"):
		var pos_simpan := Vector2(float(data_player["pos_x"]), float(data_player["pos_y"]))
		var platform := get_tree().get_first_node_in_group("PlatformSpawn") as Node2D
		var pos_selamat := platform.global_position if is_instance_valid(platform) else PlatformSpawn.POSISI_SPAWN
		if pemain.has_method("letak_pada_posisi_pulih"):
			pemain.call("letak_pada_posisi_pulih", pos_simpan, pos_selamat)
		else:
			pemain.global_position = pos_simpan
	var hp_komp := pemain.get_node_or_null("HealthComponent")
	if hp_komp != null and data_player.has("hp"):
		var hp_maks := int(hp_komp.get("max_hp"))
		hp_komp.set("hp", maxi(1, mini(int(float(data_player["hp"])), hp_maks)))
		hp_komp.set("is_dead", false)
	var tenaga_komp := pemain.get_node_or_null("EnergyComponent")
	if tenaga_komp != null and data_player.has("tenaga"):
		tenaga_komp.set("tenaga", clampf(float(data_player["tenaga"]), 0.0, float(tenaga_komp.get("max_energy"))))
	var status_pemain := pemain.get_node_or_null("StatusPemain")
	if status_pemain != null and status_pemain.has_method("pakai_data_save"):
		status_pemain.call("pakai_data_save", data_player)
	# Pulihkan state StateMachine (BaseState / AngkasaState).
	if data_player.has("state"):
		var sm := pemain.get_node_or_null("StateMachine")
		if sm != null:
			var state_baru := sm.get_node_or_null(NodePath(str(data_player["state"])))
			if state_baru != null:
				if sm.get("state_sekarang") == null:
					# State machine belum mula: biar ia guna state simpanan sebagai state awal.
					sm.set("state_awal", state_baru)
				elif sm.get("state_sekarang") != state_baru and sm.has_method("tukar_state"):
					sm.call("tukar_state", state_baru)
	if data_player.has("peralatan") and typeof(data_player.get("peralatan")) == TYPE_DICTIONARY:
		EquipAuroraRef.set_slot_items(pemain, data_player.get("peralatan", {}))
	else:
		# Keserasian simpanan lama yang hanya ada bitmask Aurora.
		EquipAuroraRef.set_mask(pemain, int(data_player.get("aurora_dipasang", 0)))
	if data_player.has("peralatan_dura"):
		EquipAuroraRef.pakai_dura_map(pemain, data_player.get("peralatan_dura", {}))
	if data_player.has("peralatan_uid") and typeof(data_player.get("peralatan_uid")) == TYPE_DICTIONARY:
		EquipAuroraRef.pakai_uid_map(pemain, data_player.get("peralatan_uid", {}))
	for slot_uid_a in EquipAuroraRef.SLOTS:
		var s_ua: String = str(slot_uid_a)
		if EquipAuroraRef.slot_aktif(pemain, s_ua) and EquipAuroraRef.uid_slot(pemain, s_ua) == "":
			EquipAuroraRef.set_uid(pemain, s_ua, DurabilityRef.uid_baru())
	EquipAuroraRef.set_kepala(pemain, int(data_player.get("kepala", 0)))
	if data_player.has("jantina") or data_player.has("gaya_rambut") \
			or data_player.has("warna_kulit") or data_player.has("warna_rambut") \
			or data_player.has("nama_pemain"):
		ProfilPemainRef.pakai_ke_pemain(pemain, data_player)
	if data_player.has("tool_weapon") and typeof(data_player.get("tool_weapon")) == TYPE_DICTIONARY:
		EquipSenjataRef.set_slot_items(pemain, data_player.get("tool_weapon", {}),
			data_player.get("tool_weapon_data", {}))
	if data_player.has("tool_weapon_uid") and typeof(data_player.get("tool_weapon_uid")) == TYPE_DICTIONARY:
		EquipSenjataRef.pakai_uid_map(pemain, data_player.get("tool_weapon_uid", {}))
	if has_node("/root/SkillManager"):
		SkillManager.pakai(data_player.get("skill", {}))
	for slot_uid_tw in EquipSenjataRef.SLOTS:
		var s_utw: String = str(slot_uid_tw)
		if EquipSenjataRef.item_slot(pemain, s_utw) != "" and EquipSenjataRef.uid_slot(pemain, s_utw) == "":
			EquipSenjataRef.set_uid_slot(pemain, s_utw, DurabilityRef.uid_baru())
	# Simpanan lama menyimpan unit equipped dalam inventori; pindahkan keluar
	# sekali sahaja supaya item equipped tidak muncul semula dalam grid.
	if not bool(data_player.get("equip_dipindah", false)):
		_migrasi_equip_lama(pemain)
		data_player["equip_dipindah"] = true
	pemain.set_meta("equip_dipindah", true)
	_pulihkan_dalam_kapal(pemain)

## Kapal yang sedang dipandu oleh pemain ini (SP). Null kalau pemain berjalan kaki.
func _kapal_dipandu_pemain(pemain: Node2D) -> Node2D:
	if pemain == null or not is_instance_valid(pemain):
		return null
	if not pemain.is_in_group("DalamKapal") and not bool(pemain.get_meta("dalam_kapal", false)):
		return null
	if not is_inside_tree():
		return null
	for nod in get_tree().get_nodes_in_group("Spaceship"):
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if not nod.has_method("dipandu") or not bool(nod.call("dipandu")):
			continue
		var pemilik = nod.get("_pemain")
		if pemilik == null or pemilik == pemain:
			return nod as Node2D
	return null

## Cari semula kapal yang disimpan ikut nama dan scene (SP sahaja).
func _kapal_tersimpan_tersedia(nama: String, scene: String) -> Node2D:
	if nama == "" or not is_inside_tree():
		return null
	for nod in get_tree().get_nodes_in_group("Spaceship"):
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if str(nod.name) != nama:
			continue
		if not nod.has_method("_naik") or not nod.has_method("dipandu"):
			continue
		if scene != "" and str(nod.scene_file_path) != "" and str(nod.scene_file_path) != scene:
			continue
		return nod as Node2D
	return null

## Pulihkan status "pemain dalam kapal" selepas load SP. Guna laluan naik
## kapal sedia ada (_naik / _ikut_pemain) supaya pemain tersembunyi, ikut
## posisi kapal, HUD kapal aktif dan butang Exit berfungsi. Kalau kapal tiada
## atau kapal rosak, pemain muncul berjalan kaki di posisi selamat.
func _pulihkan_dalam_kapal(pemain: Node2D) -> void:
	if NetworkManager.aktif or sesi_mp:
		return
	if not bool(data_player.get("dalam_kapal", false)):
		return
	if not is_instance_valid(pemain) or not is_inside_tree():
		return
	var nama_kapal := str(data_player.get("kapal_nama", ""))
	var scene_kapal := str(data_player.get("kapal_scene", ""))
	var kapal := _kapal_tersimpan_tersedia(nama_kapal, scene_kapal)
	if kapal != null:
		kapal.call("_naik")
		if bool(kapal.call("dipandu")) and pemain.is_in_group("DalamKapal"):
			return
	# Kapal hilang atau tidak boleh dinaiki: letak pemain di platform selamat.
	var platform := get_tree().get_first_node_in_group("PlatformSpawn") as Node2D
	var pos_selamat := platform.global_position if is_instance_valid(platform) else PlatformSpawn.POSISI_SPAWN
	pemain.global_position = pos_selamat
	pemain.visible = true
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	# Visual cut-out (top_level) dan collider mesti diselaraskan dengan posisi
	# baharu sebelum bingkai fizik pertama; jika tidak, collider masih di posisi
	# lama dan physics boleh menolak pemain jauh dari posisi selamat.
	var visual := pemain.get_node_or_null("AuroraVisual")
	if visual != null and visual.has_method("_kemas_kini_lapisan"):
		visual.call("_kemas_kini_lapisan")
	if pemain.has_method("_kemas_kini_kolider"):
		pemain.call("_kemas_kini_kolider")

## Pasang pilihan player creation SP pada pemain yang baru di-spawn.
## Tidak berkuat kuasa dalam MP atau bila tiada pilihan menunggu.
func pakai_profil_penciptaan(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain) or profil_penciptaan.is_empty():
		return false
	if NetworkManager.aktif or sesi_mp:
		return false
	ProfilPemainRef.pakai_ke_pemain(pemain, profil_penciptaan)
	return true

## Equip Drill/Pickaxe permulaan SP sekali sahaja semasa spawn permainan
## baharu. Guna peraturan sedia ada: Right Hand dahulu, Left Hand jika Right
## Hand penuh; item yang di-equip keluar dari inventori seperti UI Equip.
func _pakai_alat_permulaan(pemain: Node2D) -> void:
	if not _alat_permulaan_menunggu:
		return
	_alat_permulaan_menunggu = false
	if not is_instance_valid(pemain) or NetworkManager.aktif:
		return
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var ada_dipasang: bool = false
	for id_mentah in ID_ALAT_PERMULAAN:
		var id_item := str(id_mentah)
		if int(inv.bilangan_item(id_item)) <= 0:
			continue
		var slot := EquipSenjataRef.slot_tangan_auto(pemain, id_item)
		if slot == "" or not EquipSenjataRef.slot_sah_untuk_id(id_item, slot):
			continue
		var lama_id := EquipSenjataRef.item_slot(pemain, slot)
		if lama_id == id_item:
			continue
		if not bool(inv.tolak_item(id_item, 1)):
			continue
		if lama_id != "":
			var data_lama: Dictionary = EquipSenjataRef.data_slot(pemain, slot)
			if data_lama.is_empty() or str(data_lama.get("id", "")) != lama_id:
				data_lama = EquipSenjataRef.data_lalai(lama_id)
			if not data_lama.is_empty():
				inv.tambah_item(data_lama, true)
		EquipSenjataRef.set_slot(pemain, slot, id_item, EquipSenjataRef.data_lalai(id_item))
		ada_dipasang = true
	if inv.has_method("kemas_kini_selepas_batch"):
		inv.kemas_kini_selepas_batch()
	if ada_dipasang:
		pemain.set_meta("equip_dipindah", true)

## Buang satu unit bagi setiap equipment aktif daripada inventori lama (SP).
func _migrasi_equip_lama(pemain: Node2D) -> void:
	if pemain != null and is_instance_valid(pemain):
		# Pendengar inventory_dikemaskini (HUD) tidak boleh padam equipment
		# semasa migrasi lama membersihkan salinan equipped dalam beg.
		pemain.set_meta("equip_dipindah", true)
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	var perlu: Array = []
	for slot in EquipAuroraRef.SLOTS:
		if EquipAuroraRef.slot_aktif(pemain, str(slot)):
			perlu.append(EquipAuroraRef.id_untuk_slot(str(slot)))
	if perlu.is_empty():
		return
	var berubah := false
	for id_item in perlu:
		for e in inv.senarai_barang:
			if typeof(e) != TYPE_DICTIONARY or str(e.get("id", "")) != str(id_item):
				continue
			var ada := int(e.get("kuantiti", 0))
			if ada <= 0:
				continue
			e["kuantiti"] = ada - 1
			berubah = true
			break
	if berubah:
		var bersih: Array = []
		for e in inv.senarai_barang:
			if typeof(e) == TYPE_DICTIONARY and int(e.get("kuantiti", 0)) > 0:
				bersih.append(e)
		inv.senarai_barang.clear()
		for e in bersih:
			inv.senarai_barang.append(e)
		inv.inventory_dikemaskini.emit()


# Nama state pemain yang disimpan ("" kalau tiada).
func nama_state_player() -> String:
	return str(data_player.get("state", ""))


# Migrasi data simpanan lama ke format semasa. Setiap langkah bersifat
# eksplisit supaya data lama dibersihkan bila kandungan game dibuang.
# Pulangkan true kalau data berubah dan fail slot perlu ditulis semula.
func _migrasi_data_simpanan(data: Dictionary) -> bool:
	var versi := int(data.get("versi_simpanan", 0))
	var berubah := false
	if versi < 1:
		# v1: buang entri robot/pod yang dibuang dari projek.
		berubah = true
	# Tapisan scene sentiasa dijalankan (murah, idempotent) sebagai jaring
	# keselamatan kalau kandungan dibuang tanpa naikkan VERSI_SIMPANAN.
	berubah = _bersihkan_senarai_scene(data, "inventory_items") or berubah
	berubah = _bersihkan_senarai_scene(data, "placed_objects") or berubah
	berubah = _bersihkan_senarai_scene(data, "plans") or berubah
	if versi < VERSI_SIMPANAN:
		data["versi_simpanan"] = VERSI_SIMPANAN
		berubah = true
	return berubah

# Tapis satu senarai entri di dalam data simpanan. Pulangkan true kalau ada
# entri dibuang atau nilainya bukan senarai.
func _bersihkan_senarai_scene(data: Dictionary, kunci: String) -> bool:
	var senarai = data.get(kunci, [])
	if not (senarai is Array):
		data[kunci] = []
		return true
	var bersih := _tapisan_scene_wujud(senarai, kunci == "inventory_items")
	data[kunci] = bersih
	return bersih.size() < senarai.size()

# Senarai entri simpanan (inventori/objek dunia) tanpa entri yang
# scene_path-nya tiada. Entri inventori yang ada id (cth item Aurora/pistol
# tanpa scene) dikekalkan kerana dipulihkan melalui id dan ikon_path.
func _tapisan_scene_wujud(senarai: Array, kekalkan_id: bool = false) -> Array:
	var bersih: Array = []
	for data in senarai:
		if data is Dictionary:
			var path := str(data.get("scene_path", ""))
			var wujud: bool = path != "" and ResourceLoader.exists(path)
			var ada_id: bool = kekalkan_id and str(data.get("id", "")) != ""
			if wujud or ada_id:
				bersih.append(data)
	if bersih.size() < senarai.size():
		print("[Save] %d entri basi dibuang daripada simpanan (scene tiada)." % (senarai.size() - bersih.size()))
	return bersih

# Cipta semula plan perabot daripada data simpanan: instantiate preview,
# letak di posisi asal, kemudian hidupkan mod rancangan tanpa bunyi. Plan yang
# scene-nya tiada atau bertindih dengan plan lain dibuang supaya dunia sah.
func _pulihkan_rancangan(y_sort_node: Node, senarai) -> void:
	if not (senarai is Array):
		return
	for data in senarai:
		if not (data is Dictionary):
			continue
		var laluan := str(data.get("scene_path", ""))
		if laluan == "" or not ResourceLoader.exists(laluan):
			continue
		var scene := load(laluan) as PackedScene
		if scene == null:
			continue
		var nod := scene.instantiate() as Node2D
		if nod == null:
			continue
		y_sort_node.add_child(nod)
		nod.scene_file_path = laluan
		nod.global_position = Vector2(float(data.get("pos_x", 0.0)), float(data.get("pos_y", 0.0)))
		JADUAL_PERABOT.guna_putaran(nod, int(data.get("rotation", 0)))
		var rancangan = nod.get("rancangan")
		if not (rancangan is Node) or not rancangan.has_method("mulakan"):
			nod.queue_free()
			continue
		# bunyi=false: plan yang dipulihkan tidak berbunyi semasa load.
		if not bool(rancangan.call("mulakan", false)):
			push_warning("[Save] Plan di (%s, %s) tidak dapat dipulihkan (bertindih)." % [str(nod.global_position.x), str(nod.global_position.y)])
			nod.queue_free()

# Pulihkan HP/tenaga objek dunia daripada data simpanan.
func _pakai_data_objek(nod: Node, data: Dictionary) -> void:
	if nod == null:
		return
	if "hp" in nod and data.has("hp"):
		var hp_maks: float = float(nod.get("hp_maks")) if "hp_maks" in nod else float(data["hp"])
		nod.set("hp", clampf(float(data["hp"]), 1.0, hp_maks))
	if "tenaga" in nod and data.has("tenaga"):
		var tenaga_maks: float = float(nod.get("tenaga_maks")) if "tenaga_maks" in nod else float(data["tenaga"])
		nod.set("tenaga", clampf(float(data["tenaga"]), 1.0, tenaga_maks))
	# HP perabot yang diserang husk (disimpan sebagai meta, bukan properti hp).
	# Bar HP dipaparkan semula supaya struktur rosak kekal jelas selepas load.
	if data.has("hp_serangan") and nod is Node2D:
		var baki: int = maxi(1, int(data.get("hp_serangan", 1)))
		var maks: int = maxi(baki, int(data.get("hp_sasaran_maks", baki)))
		nod.set_meta("hp_serangan", baki)
		nod.set_meta("hp_sasaran_maks", maks)
		if baki < maks:
			BAR_HP_STRUKTUR.papar(nod as Node2D, baki, maks)
			KESAN_RETAK_STRUKTUR.papar(nod as Node2D, Vector2(24.0, 24.0),
				1.0 - float(baki) / float(maks))
	# State tambahan khusus objek (contoh: batch smelter yang belum siap).
	if nod.has_method("pakai_data_simpanan_tambahan"):
		nod.call("pakai_data_simpanan_tambahan", data)
