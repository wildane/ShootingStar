extends Node2D

## Ujian headless: jetpack hilang 5 durability setiap 1 damage serangan mob,
## sama seperti Space Suit dan Space Helmet, untuk SP dan MP (logik kongsi).
## - SP: HealthComponent.take_damage(..., true) tolak 5 durability jetpack;
##   damage bukan mob tidak tolak durability.
## - MP: proksi pemain server diserang mob -> server_vital tolak 5 durability
##   jetpack (dan suit/helmet), hantar equip_dura ke klien; damage bukan mob
##   (termasuk permintaan klien) tidak tolak durability.
## - Susut masa pakai jetpack kekal 1 durability setiap 18 saat.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const DurRef := preload("res://scene/Item/Durability.gd")

const ID_SUIT := "item_0038"
const ID_HELMET := "item_0039"
const ID_BACKPACK := "item_0042"
const EMAIL := "jetpack.mob@shootingstar.test"

class WsUji extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _kosong_inv() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null and typeof(inv.get("senarai_barang")) == TYPE_ARRAY:
		(inv.get("senarai_barang") as Array).clear()

func _mesaj_equip_dura(ws: WsUji) -> Dictionary:
	for i in range(ws.mesej.size() - 1, -1, -1):
		var m = ws.mesej[i]
		if typeof(m) == TYPE_DICTIONARY and str((m as Dictionary).get("kesan", "")) == "equip_dura":
			return m
	return {}

func _semak_kad_susut() -> void:
	_semak(DurRef.SUSUT_JETPACK_KEROSAKAN == 5
			and DurRef.susut_kerosakan_jetpack(1.0) == 5
			and DurRef.susut_kerosakan_jetpack(2.0) == 10
			and DurRef.susut_kerosakan_jetpack(0.0) == 0,
		"K1: SUSUT_JETPACK_KEROSAKAN = 5 (1 damage = 5, 2 damage = 10)")
	_semak(DurRef.MASA_SUSUT_JETPACK == 18.0
			and int(DurRef.langkah_masa_jetpack(0.0, 17.9, true).get("susut", -1)) == 0
			and int(DurRef.langkah_masa_jetpack(0.0, 18.0, true).get("susut", -1)) == 1,
		"K2: susut masa pakai jetpack kekal 1 durability setiap 18 saat")

func _uji_sp() -> void:
	_kosong_inv()
	var pemain: Node = ASTRO_SCENE.instantiate()
	pemain.set_meta("local", true)
	add_child(pemain)
	await _tunggu(160)
	var hc = pemain.get_node("HealthComponent")
	var status = pemain.get_node_or_null("StatusPemain")
	if status != null:
		status.set("rangkaian", false)
		status.set_process(false)
		status.set("hunger", 100.0)
		status.set("thirsty", 100.0)
	hc.set("max_hp", 10)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	_kosong_inv()
	EquipAuroraRef.set_slot_items(pemain, {
		"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK,
	})
	for slot in ["body", "head", "backpack"]:
		EquipAuroraRef.set_dura(pemain, str(slot), 100)

	hc.call("take_damage", 1.0, true)
	_semak(int(hc.get("hp")) == 9
			and EquipAuroraRef.dura_slot(pemain, "backpack") == 95
			and EquipAuroraRef.dura_slot(pemain, "body") == 95
			and EquipAuroraRef.dura_slot(pemain, "head") == 95,
		"SP1: serangan mob 1 damage tolak 5 durability jetpack (100 -> %d, suit %d, helmet %d, hp %d)" % [
			EquipAuroraRef.dura_slot(pemain, "backpack"),
			EquipAuroraRef.dura_slot(pemain, "body"),
			EquipAuroraRef.dura_slot(pemain, "head"), int(hc.get("hp"))])

	hc.call("take_damage", 2.0, true)
	_semak(int(hc.get("hp")) == 7
			and EquipAuroraRef.dura_slot(pemain, "backpack") == 85,
		"SP2: serangan mob 2 damage tolak 10 durability jetpack (95 -> %d, hp %d)" % [
			EquipAuroraRef.dura_slot(pemain, "backpack"), int(hc.get("hp"))])

	hc.call("take_damage", 1.0)
	_semak(int(hc.get("hp")) == 6
			and EquipAuroraRef.dura_slot(pemain, "backpack") == 85
			and EquipAuroraRef.dura_slot(pemain, "body") == 85
			and EquipAuroraRef.dura_slot(pemain, "head") == 85,
		"SP3: damage bukan mob tidak tolak durability jetpack (kekal %d)" %
			EquipAuroraRef.dura_slot(pemain, "backpack"))

	# Jetpack sahaja (tanpa suit/helmet) masih susut 5 setiap 1 damage mob.
	EquipAuroraRef.set_slot_items(pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain, "backpack", 100)
	hc.set("max_hp", 10)
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 1.0, true)
	_semak(int(hc.get("hp")) == 9
			and EquipAuroraRef.dura_slot(pemain, "backpack") == 95,
		"SP4: jetpack sahaja tetap susut 5 setiap 1 damage mob (100 -> %d)" %
			EquipAuroraRef.dura_slot(pemain, "backpack"))

	pemain.queue_free()
	await _tunggu(60)

func _klien_uji(ws: WsUji) -> Dictionary:
	return {
		"jenis_sambungan": "ws", "ws": ws, "enet_id": 0,
		"pos": Vector2(120.0, 120.0), "pos_dihantar": true, "lokasi": Vector2(120.0, 120.0),
		"nama": "UjiJetpackMob", "state": "base", "rot": 0.0, "rot_visual": 0.0,
		"bergerak": false, "siap": true, "putus": false, "putus_masa": 0,
		"email": EMAIL, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {}, "vital_masa": 0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "jantina": "lelaki", "kepala": 87,
		"aurora": EquipAuroraRef.mask_dari_items({
			"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK,
		}),
		"peralatan": {
			"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK,
		},
		"peralatan_dura": {"body": 100, "head": 100, "backpack": 100},
		"tool_weapon": {}, "tool_weapon_dura": {}, "equip_rev": 0,
		"mayat_id": 0, "mayat_masa": 0.0, "sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}

func _uji_mp() -> void:
	var srv = load("res://server/server_dunia.gd").new()
	srv.name = "ServerUjiJetpackMob"
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiJetpackMob"
	add_child(dunia)
	srv.set("_dunia", dunia)
	var ws := WsUji.new()
	srv.set("_klien", {1: _klien_uji(ws)})
	srv.set("_inventori_klien", {EMAIL: []})
	srv.set("_vital_klien", {EMAIL: srv.call("_vital_lalai")})
	srv.set("_lokasi_klien", {})
	srv.set("_proksi_pemain", {})
	srv.call("_kemas_kini_proksi_pemain")
	var proksi = srv._proksi_pemain.get("1")
	_semak(proksi != null, "MP0: proksi pemain server dicipta")
	if proksi == null:
		dunia.queue_free()
		srv.free()
		return
	var hc_proksi = proksi.get_node_or_null("HealthComponent")
	_semak(hc_proksi != null, "MP0b: proksi pemain ada HealthComponent")

	# Mob menyerang proksi pemain: ProksiHP -> server_dunia -> server_vital.
	ws.mesej.clear()
	hc_proksi.call("take_damage", 1.0, true)
	var kd: Dictionary = srv._klien[1]
	var pd = kd.get("peralatan_dura", {})
	var vital: Dictionary = srv._vital_klien[EMAIL]
	var msg := _mesaj_equip_dura(ws)
	var ed = msg.get("equip_dura", {}) if typeof(msg) == TYPE_DICTIONARY else {}
	var pa = ed.get("peralatan", {}) if typeof(ed) == TYPE_DICTIONARY else {}
	_semak(typeof(pd) == TYPE_DICTIONARY
			and int(pd.get("backpack", -1)) == 95
			and int(pd.get("body", -1)) == 95
			and int(pd.get("head", -1)) == 95
			and int(vital.get("hp", -1)) == 9,
		"MP1: proksi diserang mob 1 damage -> server tolak 5 durability jetpack (100 -> %s, hp %d)" % [
			str((pd as Dictionary).get("backpack", -1) if typeof(pd) == TYPE_DICTIONARY else -1),
			int(vital.get("hp", -1))])
	_semak(typeof(pa) == TYPE_DICTIONARY
			and int(pa.get("backpack", -1)) == 95
			and int(pa.get("body", -1)) == 95
			and int(pa.get("head", -1)) == 95,
		"MP2: klien terima equip_dura jetpack 95 daripada server")

	ws.mesej.clear()
	hc_proksi.call("take_damage", 2.0, true)
	kd = srv._klien[1]
	pd = kd.get("peralatan_dura", {})
	vital = srv._vital_klien[EMAIL]
	_semak(typeof(pd) == TYPE_DICTIONARY
			and int(pd.get("backpack", -1)) == 85
			and int(vital.get("hp", -1)) == 7,
		"MP3: proksi diserang mob 2 damage -> server tolak 10 durability jetpack (95 -> %s, hp %d)" % [
			str((pd as Dictionary).get("backpack", -1) if typeof(pd) == TYPE_DICTIONARY else -1),
			int(vital.get("hp", -1))])

	# Damage bukan mob dan permintaan klien tidak menolak durability.
	ws.mesej.clear()
	srv.call("_vital_aksi", 1, {"aksi": "kerosakan", "jumlah": 1.0})
	kd = srv._klien[1]
	pd = kd.get("peralatan_dura", {})
	vital = srv._vital_klien[EMAIL]
	_semak(typeof(pd) == TYPE_DICTIONARY
			and int(pd.get("backpack", -1)) == 85
			and int(pd.get("body", -1)) == 85
			and int(pd.get("head", -1)) == 85
			and int(vital.get("hp", -1)) == 6,
		"MP4: damage bukan mob tidak tolak durability jetpack (kekal %s, hp %d)" % [
			str((pd as Dictionary).get("backpack", -1) if typeof(pd) == TYPE_DICTIONARY else -1),
			int(vital.get("hp", -1))])
	srv.call("_vital_aksi", 1, {"aksi": "kerosakan", "jumlah": 1.0, "dari_mob": true})
	kd = srv._klien[1]
	pd = kd.get("peralatan_dura", {})
	_semak(typeof(pd) == TYPE_DICTIONARY
			and int(pd.get("backpack", -1)) == 85
			and int(pd.get("body", -1)) == 85
			and int(pd.get("head", -1)) == 85,
		"MP5: tanda dari_mob dari klien tidak menolak durability jetpack (kekal %s)" %
			str((pd as Dictionary).get("backpack", -1) if typeof(pd) == TYPE_DICTIONARY else -1))

	# Aplikasi snapshot equip_dura pada pemain tempatan klien.
	var pemain := Node2D.new()
	pemain.name = "PemainKlienUji"
	add_child(pemain)
	EquipAuroraRef.set_slot_items(pemain, {
		"body": ID_SUIT, "head": ID_HELMET, "backpack": ID_BACKPACK,
	})
	DurRef.pakai_equip_dura(pemain, {
		"tool_weapon": {},
		"peralatan": {"body": 85, "head": 85, "backpack": 85},
	})
	_semak(EquipAuroraRef.dura_slot(pemain, "backpack") == 85,
		"MP6: pemain klien papar durability jetpack 85 selepas snapshot server")

	for anak in dunia.get_children():
		anak.queue_free()
	pemain.queue_free()
	dunia.queue_free()
	srv.free()
	await _tunggu(60)

func _jalan() -> void:
	_semak_kad_susut()
	await _uji_sp()
	await _uji_mp()
	print("HASIL JETPACK KEROSAKAN MOB: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
