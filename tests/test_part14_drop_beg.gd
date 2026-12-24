extends Node2D

## Ujian Part 14: drop barang & beg (SP dan MP).
## SP: --mod=sp
## MP (server ujian port 8899 + salinan JSON /tmp): --mod=mp --url=ws://127.0.0.1:8899 --data-dir=/tmp/.../ShootingStar

const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const BEG_PNG := preload("res://ikon/bag_kapsul/bag_kapsul_atas_v2_256.png")
const STORAGE_SCENE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SHIP_SCENE := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const HEALTH_SCRIPT := preload("res://scene/astro/HealthComponent.gd")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

var URL := "ws://127.0.0.1:8899"
var MODE := "sp"
var DATA_DIR := ""
var lulus: bool = true
var _ws: WebSocketPeer = null
var _simpan: Dictionary = {}
var _beg_n: int = 0
var _inv_n: int = 0
var _init: bool = false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
		elif arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--data-dir="):
			DATA_DIR = arg.trim_prefix("--data-dir=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _item(id: String, nama: String, ikon_path: String, scene_path: String, kuantiti: int) -> Dictionary:
	return {
		"id": id, "nama": nama, "ikon": load(ikon_path), "ikon_path": ikon_path,
		"scene_path": scene_path, "kuantiti": kuantiti,
	}

func _steel(q: int) -> Dictionary:
	return _item("item_0009", "Steel", "res://scene/Item/0009Steel/Image_steel.png",
		"res://scene/Item/0009Steel/Steel.tscn", q)

func _silica(q: int) -> Dictionary:
	return _item("item_0003", "Raw Silica", "res://scene/Item/0003RawSilica/Image_495.png",
		"res://scene/Item/0003RawSilica/0003RawSilica.tscn", q)

func _water(q: int) -> Dictionary:
	return _item("item_0010", "Bottle of Water",
		"res://scene/Item/0010BottleOfWater/Image_water_bottle.png",
		"res://scene/Item/0010BottleOfWater/BottleOfWater.tscn", q)

func _cooked(q: int) -> Dictionary:
	return _item("item_0034", "Cooked Fish",
		"res://scene/Item/0034IkanMasak/Image_ikan_masak.png",
		"res://scene/Item/0034IkanMasak/0034IkanMasak.tscn", q)

func _pemain(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUjian"
	p.add_to_group("Player")
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	return p

func _cari_beg_di(pos: Vector2, radius: float = 40.0) -> Node:
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and (b as Node2D).global_position.distance_to(pos) <= radius:
			return b
	return null

func _jumlah(senarai: Array, id: String) -> int:
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _typed_dicts(senarai: Array) -> Array[Dictionary]:
	var hasil: Array[Dictionary] = []
	for e in senarai:
		hasil.append(e)
	return hasil

func _set_inv(senarai: Array) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	var inv := get_node("/root/InventoryManager")
	var pemain := _pemain(Vector2.ZERO)
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	await get_tree().process_frame

	# 0. PNG dan pemalar.
	_semak(BEG_PNG.get_size() == Vector2(256.0, 256.0),
		"SP0: PNG beg kapsul 256x256 (%.0fx%.0f)" % [BEG_PNG.get_size().x, BEG_PNG.get_size().y])
	_semak(absf(float(BEG_SCRIPT.MASA_DESPAWN) - 600.0) <= 0.001,
		"SP0b: beg despawn 10 minit (%.0f s)" % float(BEG_SCRIPT.MASA_DESPAWN))
	_semak(absf(float(BEG_SCRIPT.JARAK_DEKAT) - 56.0) <= 0.001,
		"SP0c: jarak butang beg sama 56 px")

	# 1. UI beg + pilih item (bukan ambil semua).
	pemain.global_position = Vector2(1000.0, 1020.0)
	_set_inv([])
	await get_tree().process_frame
	var beg = BEG_SCRIPT.spawn(self, Vector2(1000.0, 1000.0), [_steel(3), _silica(2)])
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(beg != null and is_instance_valid(beg), "SP1: beg SP spawn dengan kandungan")
	var butang: Button = beg.get("_butang")
	_semak(butang != null and butang.visible, "SP2: dekat beg -> butang inventori muncul")
	_semak(butang != null and butang.anchor_left == 1.0 and butang.anchor_right == 1.0 \
		and butang.custom_minimum_size == Vector2(46.0, 46.0),
		"SP3: butang inventori beg di sebelah kanan dan saiz 46x46 macam butang Board")
	beg.call("_togol_panel")
	var panel = beg.get("_panel")
	_semak(panel != null and panel.visible, "SP4: tekan butang -> panel inventori beg terbuka")
	var tajuk = panel.get_node_or_null("VBox/Tajuk/LabelSimpanan")
	if tajuk == null:
		tajuk = panel.find_child("LabelSimpanan", true, false)
	_semak(tajuk != null and str(tajuk.text) == "BAG INVENTORY",
		"SP5: tajuk UI English BAG INVENTORY (%s)" % (str(tajuk.text) if tajuk != null else "tiada"))
	_semak(str(panel.get("mod_sumber")) == "beg", "SP6: panel guna mod sumber beg")
	var e_steel = beg.call("_cari_entri", "item_0009")
	var e_silica = beg.call("_cari_entri", "item_0003")
	_semak(e_steel != null and e_silica != null, "SP7: beg simpan dua jenis item")
	# Double-tap/ambil satu: hanya item dipilih, item lain kekal.
	panel.call("_pindah_satu", e_steel, true)
	await get_tree().process_frame
	_semak(int(inv.call("bilangan_item", "item_0009")) == 1 \
		and beg.call("bilangan_simpanan", "item_0009") == 2 \
		and beg.call("bilangan_simpanan", "item_0003") == 2,
		"SP8: pilih Steel ambil 1 keping sahaja; Steel baki 2, Silica kekal 2")
	# Seret stack item lain: hanya item itu diambil semua.
	panel.call("_ambil", e_silica)
	await get_tree().process_frame
	_semak(int(inv.call("bilangan_item", "item_0003")) == 2 \
		and beg.call("bilangan_simpanan", "item_0003") == 0 \
		and beg.call("bilangan_simpanan", "item_0009") == 2,
		"SP9: pilih Raw Silica ambil stack 2; Steel tidak tersentuh")
	# Beg belum boleh menerima simpanan (Part 13 belum buat butang Drop).
	panel.call("_simpan", {"id": "item_0009"})
	await get_tree().process_frame
	_semak(int(inv.call("bilangan_item", "item_0009")) == 1 \
		and beg.call("bilangan_simpanan", "item_0009") == 2,
		"SP10: mod beg tidak menyimpan barang pemain ke beg")
	# Beg kosong kekal sehingga timer.
	panel.call("_pindah_satu", beg.call("_cari_entri", "item_0009"), true)
	panel.call("_pindah_satu", beg.call("_cari_entri", "item_0009"), true)
	await get_tree().process_frame
	_semak((beg.get("simpanan") as Array).is_empty() and is_instance_valid(beg) and not beg.is_queued_for_deletion(),
		"SP11: beg kosong kekal (menunggu despawn 10 minit)")
	# Despawn SP (timer dipercepat untuk ujian).
	beg.set("_baki_despawn", 0.05)
	await _tunggu(250)
	_semak(not is_instance_valid(beg), "SP12: beg despawn bila baki masa habis (barang hilang)")
	# Data simpan/muat beg SP.
	var beg_data = BEG_SCRIPT.spawn(self, Vector2(1200.0, 1200.0), [_steel(4)], 123.0)
	await get_tree().process_frame
	var data_beg: Dictionary = beg_data.call("ke_data")
	var beg_muat = BEG_SCRIPT.dari_data(self, data_beg)
	await get_tree().process_frame
	_semak(beg_muat != null and absf(beg_muat.global_position.x - 1200.0) < 0.01 \
		and beg_muat.call("bilangan_simpanan", "item_0009") == 4 \
		and absf(float(beg_muat.get("_baki_despawn")) - 123.0) < 0.2,
		"SP13: data beg SP (posisi, kandungan, baki despawn) simpan/muat bulat (pos %.1f, baki %.2f)"
		% [beg_muat.global_position.x if beg_muat != null else -1.0, float(beg_muat.get("_baki_despawn")) if beg_muat != null else -1.0])
	beg_data.queue_free()
	beg_muat.queue_free()
	await get_tree().process_frame

	# 1b. Panel BAG: Use sentiasa kelihatan tetapi disabled untuk item grid BAG;
	# makanan/minuman hanya boleh di-Use dari inventori Player.
	var status_use = load("res://scene/astro/StatusPemain.gd").new()
	status_use.name = "StatusPemain"
	pemain.add_child(status_use)
	status_use.set_process(false)
	_set_inv([_water(2), _cooked(1), _steel(2)])
	var beg_use = BEG_SCRIPT.spawn(self, Vector2(1000.0, 1000.0), [_water(2), _cooked(1), _steel(2)])
	await get_tree().process_frame
	await get_tree().process_frame
	beg_use.call("_togol_panel")
	var panel_use = beg_use.get("_panel")
	await get_tree().process_frame
	panel_use.call("_papar_keterangan", beg_use.call("_cari_entri", "item_0009"), true)
	await get_tree().process_frame
	_semak(panel_use.butang_use != null and panel_use.butang_use.visible \
		and panel_use.butang_use.disabled and panel_use.butang_drop.visible \
		and not panel_use.butang_drop.disabled and panel_use.butang_drop_semua.visible \
		and not panel_use.butang_drop_semua.disabled,
		"SP13b: panel beg Steel -> Use disabled, Drop/Drop All aktif")
	panel_use.call("_papar_keterangan", beg_use.call("_cari_entri", "item_0010"), true)
	await get_tree().process_frame
	_semak(panel_use.butang_use != null and panel_use.butang_use.visible \
		and panel_use.butang_use.disabled and panel_use.butang_use.text == "Use",
		"SP13c: panel beg Bottle of Water dari grid BAG -> Use disabled")
	panel_use.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(int(beg_use.call("bilangan_simpanan", "item_0010")) == 2 \
		and absf(float(status_use.get("_pulih_thirsty"))) <= 0.01,
		"SP13d: Use dari grid BAG ditolak; stok beg dan Thirsty tidak berubah")
	# Item makanan dari grid Player (bawah) boleh di-Use.
	var air_pemain = panel_use.call("_cari_data_keterangan", false)
	for e in get_node("/root/InventoryManager").senarai_barang:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == "item_0010":
			air_pemain = e
			break
	panel_use.call("_papar_keterangan", air_pemain, false)
	await get_tree().process_frame
	_semak(panel_use.butang_use != null and panel_use.butang_use.visible \
		and not panel_use.butang_use.disabled,
		"SP13e: panel beg Bottle of Water dari grid Player -> Use aktif")
	panel_use.butang_use.pressed.emit()
	await get_tree().process_frame
	_semak(int(get_node("/root/InventoryManager").call("bilangan_item", "item_0010")) == 1 \
		and absf(float(status_use.get("_pulih_thirsty")) - 45.0) <= 0.01 \
		and int(beg_use.call("bilangan_simpanan", "item_0010")) == 2,
		"SP13f: Use Bottle of Water dari Player -> Player -1, Thirsty +45, beg kekal")
	beg_use.call("_tutup_panel")
	beg_use.queue_free()
	await get_tree().process_frame

	# 2. Pemain mati -> inventori + equipment dipakai jatuh sebagai beg;
	# equipment dikosongkan untuk respawn.
	pemain.global_position = Vector2(300.0, 300.0)
	_set_inv([_steel(2), _silica(1), EquipSuitRef.data_suit(),
		EquipAuroraRef.data_item("head"), EquipAuroraRef.data_item("backpack")])
	pemain.set_meta(EquipSuitRef.META_AKTIF, true)
	pemain.set_meta(EquipAuroraRef.META_SLOT, {"head": "item_0039", "backpack": "item_0042"})
	pemain.set_meta(EquipAuroraRef.META_MASK, 2 | 16)
	await get_tree().process_frame
	var hp := HEALTH_SCRIPT.new()
	hp.name = "HealthComponent"
	pemain.add_child(hp)
	await get_tree().process_frame
	inv._memulihkan = false
	hp.call("play_player_death_sequence")
	await _tunggu(650)
	var beg_mati = _cari_beg_di(Vector2(300.0, 300.0))
	_semak(beg_mati != null, "SP14: pemain mati -> beg spawn di posisi pemain")
	_semak((inv.get("senarai_barang") as Array).is_empty(), "SP15: inventori pemain kosong selepas drop")
	_semak(beg_mati != null and beg_mati.call("bilangan_simpanan", "item_0009") == 2 \
		and beg_mati.call("bilangan_simpanan", "item_0003") == 1,
		"SP16: semua barang inventori masuk beg (Steel 2, Silica 1)")
	_semak(beg_mati != null and beg_mati.call("bilangan_simpanan", EquipSuitRef.ID_SUIT) == 1 \
		and beg_mati.call("bilangan_simpanan", "item_0039") == 1 \
		and beg_mati.call("bilangan_simpanan", "item_0042") == 1,
		"SP16b: equipment dipakai (suit, helmet, backpack) turut masuk beg")
	_semak(not EquipSuitRef.suit_aktif(pemain) and EquipAuroraRef.slot_items(pemain).is_empty() \
		and EquipAuroraRef.mask_aktif(pemain) == 0,
		"SP16c: tiada equipment equipped lagi selepas mati")
	# Klien MP: mati dan respawn turut mengosongkan equipment.
	hp.set("is_dead", false)
	hp.set("rangkaian", true)
	pemain.set_meta(EquipSuitRef.META_AKTIF, true)
	pemain.set_meta(EquipAuroraRef.META_SLOT, {"head": "item_0039", "backpack": "item_0042"})
	pemain.set_meta(EquipAuroraRef.META_MASK, 2 | 16)
	hp.call("pakai_hp_server", 0, true)
	_semak(not EquipSuitRef.suit_aktif(pemain) and EquipAuroraRef.mask_aktif(pemain) == 0,
		"SP16d: klien MP mati mengosongkan equipment")
	pemain.set_meta(EquipSuitRef.META_AKTIF, true)
	pemain.set_meta(EquipAuroraRef.META_SLOT, {"head": "item_0039"})
	pemain.set_meta(EquipAuroraRef.META_MASK, 2)
	hp.call("pakai_hp_server", hp.max_hp, false)
	_semak(not EquipSuitRef.suit_aktif(pemain) and EquipAuroraRef.slot_items(pemain).is_empty(),
		"SP16e: respawn MP tiada equipment equipped lagi")
	if beg_mati != null:
		beg_mati.queue_free()
	pemain.queue_free()
	await get_tree().process_frame

	# 3. Perabot (storage) musnah -> kandungan jatuh sebagai beg.
	pemain = _pemain(Vector2(500.0, 500.0))
	await get_tree().process_frame
	var storage = STORAGE_SCENE.instantiate()
	add_child(storage)
	storage.global_position = Vector2(460.0, 460.0)
	await get_tree().process_frame
	storage.set_meta("hp_serangan", 1)
	storage.set("simpanan", _typed_dicts([_steel(3), _silica(2)]))
	storage.call("_roboh_sekarang")
	await get_tree().process_frame
	var beg_perabot = _cari_beg_di(Vector2(460.0, 460.0))
	_semak(beg_perabot != null and beg_perabot.call("bilangan_simpanan", "item_0009") == 3 \
		and beg_perabot.call("bilangan_simpanan", "item_0003") == 2,
		"SP17: storage musnah -> beg berisi kandungan storage")
	if beg_perabot != null:
		beg_perabot.queue_free()
	await get_tree().process_frame

	# 4. Kapal musnah -> butang inventori bawah Scrap, despawn 600 s, scrap jatuh beg.
	pemain.global_position = Vector2(0.0, 20.0)
	var kapal = SHIP_SCENE.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2.ZERO
	await get_tree().process_frame
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame
	kapal.set("simpanan", _typed_dicts([_steel(3), _silica(1)]))
	kapal.call("_rosakkan_kapal")
	await get_tree().process_frame
	kapal.call("_segarkan_butang")
	var btn_scrap: Button = kapal.get("_butang_scrap")
	var btn_inv: Button = kapal.get("_butang_inventori")
	_semak(bool(kapal.get("_rosak")) and absf(float(kapal.get("_baki_despawn_rosak")) - 600.0) <= 0.01,
		"SP18: kapal rosak mula timer despawn 600 s")
	_semak(btn_scrap != null and btn_scrap.visible and btn_inv != null and btn_inv.visible,
		"SP19: kapal rosak dekat -> butang Scrap dan butang inventori muncul")
	_semak(btn_inv != null and btn_scrap != null and btn_inv.get_parent() == btn_scrap.get_parent() \
		and btn_inv.get_index() > btn_scrap.get_index(),
		"SP20: butang inventori berada di bawah butang Scrap")
	kapal.call("_togol_panel_inventori")
	var panel_kapal = kapal.get("_panel_inventori")
	_semak(panel_kapal != null and panel_kapal.visible,
		"SP21: tekan butang inventori kapal rosak -> panel inventori kapal terbuka")
	panel_kapal.call("_pindah_satu", kapal.call("_cari_entri_simpanan", "item_0009"), true)
	await get_tree().process_frame
	_semak(int(inv.call("bilangan_item", "item_0009")) >= 1 and kapal.call("bilangan_simpanan", "item_0009") == 2,
		"SP22: pilih barang dari kapal rosak (Steel 1 diambil, baki 2)")
	kapal.call("_tutup_panel_inventori")
	# Despawn kapal rosak selepas timer habis (tanpa scrap).
	kapal.set("_baki_despawn_rosak", 0.05)
	kapal.call("_process", 0.1)
	_semak(kapal.is_queued_for_deletion(), "SP23: kapal rosak despawn bila timer habis")
	await get_tree().process_frame
	# Kapal rosak discrap -> sisa barang jatuh sebagai beg.
	var kapal2 = SHIP_SCENE.instantiate()
	add_child(kapal2)
	kapal2.global_position = Vector2(700.0, 100.0)
	await get_tree().process_frame
	kapal2.set_physics_process(false)
	kapal2.set_process(false)
	await get_tree().process_frame
	kapal2.set("simpanan", _typed_dicts([_steel(2)]))
	kapal2.set("_rosak", true)
	kapal2.set("hp", 0.0)
	kapal2.call("_selesai_scrap")
	await get_tree().process_frame
	var beg_scrap = _cari_beg_di(Vector2(700.0, 100.0))
	_semak(beg_scrap != null and beg_scrap.call("bilangan_simpanan", "item_0009") == 2,
		"SP24: kapal discrap -> sisa simpanan jatuh sebagai beg")
	if beg_scrap != null:
		beg_scrap.queue_free()
	await get_tree().process_frame

	# 5. Timer beg server (logik MP) tamat -> beg dibuang dan fail dikemas kini.
	var srv = load("res://server/server_beg.gd").new()
	add_child(srv)
	srv.set("_beg", {"1": {"id": 1, "x": 10.0, "y": 20.0, "baki": 0.1, "simpanan": [_steel(1)]}})
	srv.set("_beg_id_seterusnya", 2)
	srv.call("_simpan_beg")
	srv.call("_tick_beg", 0.2)
	_semak((srv.get("_beg") as Dictionary).is_empty(),
		"SP25: timer beg server tamat -> beg dibuang (barang hilang)")
	_semak(absf(float(srv.MASA_DESPAWN_BEG) - 600.0) <= 0.001,
		"SP26: pemalar despawn beg server 600 s")
	srv.queue_free()

	# 6. Server MP: _beg_guna (validasi + vital) dan _kapal_guna.
	var emel_srv := "part14@shootingstar.test"
	var srv_v = load("res://server/server_vital.gd").new()
	add_child(srv_v)
	srv_v.set("_klien", {1: {"email": emel_srv, "siap": false,
		"pos": Vector2(100.0, 100.0), "dalam_kapal": false}})
	srv_v.set("_vital_klien", {})
	srv_v.set("_inventori_klien", {})
	srv_v.set("_beg", {"7": {"id": 7, "x": 100.0, "y": 100.0, "baki": 600.0,
		"simpanan": [
			{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 2},
			{"id": "item_0009", "nama": "Steel", "kuantiti": 1},
		]}})
	srv_v.set("_beg_id_seterusnya", 8)
	srv_v.call("_beg_guna", 1, {"beg": 7, "id": "item_0009"})
	var b_srv: Dictionary = (srv_v.get("_beg") as Dictionary)["7"]
	_semak(_jumlah(b_srv.get("simpanan", []), "item_0009") == 1 \
		and _jumlah(b_srv.get("simpanan", []), "item_0010") == 2 \
		and (srv_v.get("_vital_klien") as Dictionary).get(emel_srv, {}).get("pulih_thirsty", 0.0) == 0.0,
		"SP27: server beg_guna tolak Steel (bukan makanan)")
	srv_v.call("_beg_guna", 1, {"beg": 7, "id": "item_0010"})
	b_srv = (srv_v.get("_beg") as Dictionary)["7"]
	var v_srv: Dictionary = (srv_v.get("_vital_klien") as Dictionary).get(emel_srv, {})
	_semak(_jumlah(b_srv.get("simpanan", []), "item_0010") == 2 \
		and _jumlah(b_srv.get("simpanan", []), "item_0009") == 1 \
		and float(v_srv.get("pulih_thirsty", 0.0)) == 0.0,
		"SP28: server beg_guna air dari grid BAG ditolak; stok dan vital kekal")
	var klien_srv: Dictionary = srv_v.get("_klien")
	klien_srv[1]["pos"] = Vector2(1000.0, 1000.0)
	srv_v.set("_klien", klien_srv)
	srv_v.call("_beg_guna", 1, {"beg": 7, "id": "item_0010"})
	b_srv = (srv_v.get("_beg") as Dictionary)["7"]
	_semak(_jumlah(b_srv.get("simpanan", []), "item_0010") == 2,
		"SP29: server beg_guna dari jauh ditolak")
	srv_v.queue_free()
	await get_tree().process_frame

	# Server MP mati: equipment yang dipakai turut drop ke beg dan dikosongkan.
	var emel_mati := "part14mati@shootingstar.test"
	var srv_m = load("res://server/server_vital.gd").new()
	add_child(srv_m)
	srv_m.set("_klien", {1: {"email": emel_mati, "siap": false,
		"pos": Vector2(50.0, 50.0), "dalam_kapal": false,
		"suit": true, "aurora": 18, "peralatan": {"head": "item_0039", "backpack": "item_0042"}}})
	srv_m.set("_vital_klien", {})
	srv_m.set("_inventori_klien", {emel_mati: [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 1}]})
	srv_m.set("_beg", {})
	srv_m.set("_beg_id_seterusnya", 1)
	srv_m.set("_lokasi_klien", {})
	var v_m: Dictionary = srv_m.call("_vital_email", emel_mati)
	srv_m.call("_vital_terapkan_kerosakan", 1, emel_mati, v_m, {"jumlah": 100.0})
	var beg_srv_m: Dictionary = (srv_m.get("_beg") as Dictionary).get("1", {})
	var klien_m: Dictionary = (srv_m.get("_klien") as Dictionary).get(1, {})
	_semak(_jumlah(beg_srv_m.get("simpanan", []), "item_0009") == 1 \
		and _jumlah(beg_srv_m.get("simpanan", []), EquipSuitRef.ID_SUIT) == 1 \
		and _jumlah(beg_srv_m.get("simpanan", []), "item_0039") == 1 \
		and _jumlah(beg_srv_m.get("simpanan", []), "item_0042") == 1,
		"SP31: server mati -> beg ada inventori + suit, helmet, backpack")
	_semak(not bool(klien_m.get("suit", true)) and int(klien_m.get("aurora", -1)) == 0 \
		and (klien_m.get("peralatan", {}) as Dictionary).is_empty() \
		and (srv_m.get("_inventori_klien").get(emel_mati, ["x"]) as Array).is_empty(),
		"SP32: server mati -> equipment dan inventori dikosongkan")
	srv_m.queue_free()
	await get_tree().process_frame

	var srv_k = load("res://server/server_kapal.gd").new()
	add_child(srv_k)
	srv_k.set("_klien", {1: {"email": emel_srv, "siap": false,
		"pos": Vector2(100.0, 100.0), "dalam_kapal": false}})
	srv_k.set("_vital_klien", {})
	srv_k.set("_inventori_klien", {})
	var k_srv: Dictionary = srv_k.call("_kapal_norm", {"jenis": "kapal_kecil",
		"pemilik": emel_srv, "x": 100.0, "y": 100.0, "penunggang": 1,
		"simpanan": [{"id": "item_0010", "nama": "Bottle of Water", "kuantiti": 2}]}, 1)
	srv_k.set("_kapal", {1: k_srv})
	srv_k.call("_kapal_guna", 1, {"kapal": 1, "id": "item_0010"})
	var k_semasa: Dictionary = (srv_k.get("_kapal") as Dictionary)[1]
	var v_srv_k: Dictionary = (srv_k.get("_vital_klien") as Dictionary).get(emel_srv, {})
	_semak(_jumlah(k_semasa.get("simpanan", []), "item_0010") == 2 \
		and float(v_srv_k.get("pulih_thirsty", 0.0)) == 0.0,
		"SP30: server kapal_guna air dari grid Ship ditolak; stok dan vital kekal")
	srv_k.queue_free()
	await get_tree().process_frame

# ==========================================================
# MP (server ujian port 8899)
# ==========================================================
func _proses_ws() -> void:
	if _ws == null:
		return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var d = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var jenis := str(d.get("type", ""))
		if jenis == "ping":
			_ws.send_text(JSON.stringify({"type": "pong"}))
			continue
		_simpan[jenis] = d
		if jenis == "init":
			_init = true
		elif jenis == "beg":
			_beg_n += 1
		elif jenis == "inventori":
			_inv_n += 1

func _pump(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		await get_tree().process_frame

func _tunggu_mp(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		_proses_ws()
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _hantar(d: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(d))

func _senarai_beg() -> Array:
	var d = _simpan.get("beg", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("beg", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _beg_id(id: int) -> Dictionary:
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) == id:
			return b
	return {}

func _kapal_id(id: int) -> Dictionary:
	var d = _simpan.get("kapal", {})
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("kapal", null)) != TYPE_ARRAY:
		return {}
	for k in d["kapal"]:
		if typeof(k) == TYPE_DICTIONARY and int(k.get("id", 0)) == id:
			return k
	return {}

func _senarai_inv() -> Array:
	var d = _simpan.get("inventori", {})
	if typeof(d) != TYPE_DICTIONARY:
		return []
	var s = d.get("items", [])
	return s if typeof(s) == TYPE_ARRAY else []

func _mp_sambung(email: String) -> String:
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(URL)
	var akhir := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < akhir and _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_proses_ws()
		await get_tree().process_frame
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ""
	_ws.send_text(JSON.stringify({"type": "join", "email": email, "name": "Part14"}))
	if not await _tunggu_mp(6000, func(): return _init):
		return ""
	return str((_simpan["init"] as Dictionary).get("id", ""))

func _uji_mp() -> void:
	# Server ujian dimulakan dengan fixture beg id 7 (Steel 3, Silica 2, baki 600).
	var id := await _mp_sambung("part14@shootingstar.test")
	_semak(id != "", "MP0: klien bersambung ke server ujian dan terima init")
	if id == "":
		return
	var ada_beg := await _tunggu_mp(3000, func(): return _beg_id(7).size() > 0 and _simpan.has("kapal"))
	_semak(ada_beg, "MP1: beg server dimuat dari fail JSON dan dihantar masa join")
	var b7 := _beg_id(7)
	_semak(int(b7.get("id", 0)) == 7 and _jumlah(b7.get("simpanan", []), "item_0009") == 3 \
		and _jumlah(b7.get("simpanan", []), "item_0003") == 2 \
		and absf(float(b7.get("baki", 0.0)) - 600.0) <= 400.0,
		"MP2: beg id 7 ada kandungan dan baki despawn ~10 minit (%.1f s)" % float(b7.get("baki", 0.0)))
	_hantar({"type": "pos", "x": 141.0, "y": 250.0})
	await _pump(150)
	var n_beg := _beg_n
	var n_inv := _inv_n
	_hantar({"type": "beg_ambil", "beg": 7, "id": "item_0009", "jumlah": 1})
	var dapat := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _inv_n > n_inv)
	_semak(dapat and _jumlah(_beg_id(7).get("simpanan", []), "item_0009") == 2 \
		and _jumlah(_beg_id(7).get("simpanan", []), "item_0003") == 2 \
		and _jumlah(_senarai_inv(), "item_0009") == 1,
		"MP3: beg_ambil pilih Steel 1 -> beg baki 2, Silica kekal 2, inventori dapat 1")
	# Jauh dari beg: server tolak.
	_hantar({"type": "pos", "x": 1000.0, "y": 1000.0})
	await _pump(250)
	n_beg = _beg_n
	_hantar({"type": "beg_ambil", "beg": 7, "id": "item_0003", "jumlah": 1})
	await _pump(300)
	_semak(_jumlah(_beg_id(7).get("simpanan", []), "item_0003") == 2 \
		and _jumlah(_senarai_inv(), "item_0003") == 0,
		"MP4: ambil dari jauh ditolak server")
	# Kembali dekat dan mati -> inventori jatuh sebagai beg baharu.
	_hantar({"type": "pos", "x": 141.0, "y": 250.0})
	await _pump(250)
	n_beg = _beg_n
	n_inv = _inv_n
	_hantar({"type": "vital_gerak", "aksi": "kerosakan", "jumlah": 100.0})
	var mati := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _inv_n > n_inv \
		and _senarai_beg().size() >= 2)
	_semak(mati, "MP5: pemain mati di server -> beg baharu dihantar ke klien")
	_semak((_senarai_inv() as Array).is_empty(), "MP6: inventori server kosong selepas pemain mati drop")
	var beg_mati := {}
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) != 7:
			beg_mati = b
			break
	_semak(not beg_mati.is_empty() and _jumlah(beg_mati.get("simpanan", []), "item_0009") == 1,
		"MP7: beg mati mengandungi Steel 1 yang dipegang pemain")
	# Ambil barang terakhir dari beg mati: beg kosong masih kekal (despawn ikut timer).
	if not beg_mati.is_empty():
		var id_mati := int(beg_mati.get("id", 0))
		n_beg = _beg_n
		n_inv = _inv_n
		_hantar({"type": "beg_ambil", "beg": id_mati, "id": "item_0009", "jumlah": 1})
		var ambil := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _inv_n > n_inv)
		_semak(ambil and _jumlah(_beg_id(id_mati).get("simpanan", []), "item_0009") == 0 \
			and not _beg_id(id_mati).is_empty(),
			"MP8: beg kosong selepas diambil masih kekal sehingga timer despawn")
		_semak(_jumlah(_senarai_inv(), "item_0009") == 1,
			"MP9: item terakhir masuk inventori server")
	# Perabot musnah (storage) melalui server -> kandungan jadi beg.
	_hantar({"type": "pos", "x": 160.0, "y": 250.0})
	await _pump(200)
	n_beg = _beg_n
	_hantar({"type": "storage_demolish", "x": 160.0, "y": 250.0})
	var stor_musnah := await _tunggu_mp(3000, func(): return _beg_n > n_beg and _senarai_beg().size() >= 3)
	var beg_stor := {}
	for b in _senarai_beg():
		if typeof(b) == TYPE_DICTIONARY and int(b.get("id", 0)) >= 9 and Vector2(float(b.get("x", 0.0)), float(b.get("y", 0.0))).distance_to(Vector2(160.0, 250.0)) <= 8.0:
			beg_stor = b
			break
	_semak(stor_musnah and not beg_stor.is_empty() and _jumlah(beg_stor.get("simpanan", []), "item_0003") == 2,
		"MP10: storage musnah di server -> beg berisi kandungan storage dihantar ke klien")
	# Kapal rosak: ambil barang melalui kapal_pindah ke_beg tanpa penunggang.
	var kapal_fix := _kapal_id(1)
	_semak(not kapal_fix.is_empty() and bool(kapal_fix.get("rosak", false)) \
		and int(kapal_fix.get("penunggang", 0)) == 0 \
		and _jumlah(kapal_fix.get("simpanan", []), "item_0003") == 2 \
		and absf(float(kapal_fix.get("baki_rosak", 0.0)) - 600.0) <= 400.0,
		"MP11: kapal rosak server ada simpanan, tiada penunggang dan baki despawn ~10 minit (%.1f s)" % float(kapal_fix.get("baki_rosak", 0.0)))
	_hantar({"type": "pos", "x": 150.0, "y": 250.0})
	await _pump(200)
	n_inv = _inv_n
	_hantar({"type": "kapal_pindah", "kapal": 1, "id": "item_0003", "jumlah": 1, "arah": "ke_beg"})
	var kapal_ambil := await _tunggu_mp(3000, func(): return _inv_n > n_inv \
		and _jumlah(_senarai_inv(), "item_0003") == 1 \
		and _jumlah(_kapal_id(1).get("simpanan", []), "item_0003") == 1)
	var kapal_baru := _kapal_id(1)
	_semak(kapal_ambil and not kapal_baru.is_empty() \
		and _jumlah(kapal_baru.get("simpanan", []), "item_0003") == 1,
		"MP12: pilih Raw Silica dari kapal rosak -> inventori dapat 1, kapal baki 1")
	# Fail simpanan server dikemas kini.
	if DATA_DIR != "":
		var path := DATA_DIR.path_join("beg_server.json")
		var f := FileAccess.open(path, FileAccess.READ)
		_semak(f != null, "MP13: fail beg_server.json wujud (%s)" % path)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			_semak(typeof(data) == TYPE_DICTIONARY and typeof(data.get("beg", null)) == TYPE_DICTIONARY \
				and data["beg"].size() >= 3 and int(data.get("id_seterusnya", 0)) >= 10,
				"MP14: beg tersimpan ke fail JSON server (id_seterusnya, kandungan, baki)")
	# Ujian despawn beg server (timer pendek, logik yang sama 600 s).
	var srv = load("res://server/server_beg.gd").new()
	add_child(srv)
	srv.set("_beg", {"99": {"id": 99, "x": 0.0, "y": 0.0, "baki": 0.2, "simpanan": [{"id": "item_0009", "nama": "Steel", "kuantiti": 1}]}})
	srv.call("_tick_beg", 0.3)
	await get_tree().process_frame
	_semak((srv.get("_beg") as Dictionary).is_empty(), "MP15: beg server despawn bila baki tamat (600 s penuh)")
	srv.queue_free()

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	if _ws != null:
		_ws.close()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
