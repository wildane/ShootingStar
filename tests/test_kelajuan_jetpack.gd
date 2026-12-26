extends Node

## Ujian headless kelajuan pergerakan ikut Basic EVA Jetpack (SP/MP):
## - Angkasa + jetpack berdura: kelajuan asal penuh.
## - Angkasa tanpa jetpack / durability 0: separuh kelajuan asal.
## - BaseState (kapal/stesen): kelajuan normal tanpa jetpack.
## - Logik kongsi SP/server MP, faktor proksi MP dan speed_peratus server.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const DurRef := preload("res://scene/Item/Durability.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const ID_BACKPACK := "item_0042"
const EMAIL := "jetpack.speed@shootingstar.test"

var lulus: bool = true

func _ready() -> void:
	NetworkManager.aktif = false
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

func _semak_helper() -> void:
	_semak(DurRef.faktor_kelajuan_jetpack_peta(
			{"backpack": ID_BACKPACK}, {"backpack": 100}) == 1.0
			and DurRef.faktor_kelajuan_jetpack_peta(
				{"backpack": ID_BACKPACK}, {}) == 1.0
			and DurRef.faktor_kelajuan_jetpack_peta({}, {}) == 0.5
			and DurRef.faktor_kelajuan_jetpack_peta(
				{"backpack": ID_BACKPACK}, {"backpack": 0}) == 0.5,
		"Helper: jetpack aktif = 1.0; tiada/dura 0 = 0.5; dura lama = 100")

func _gerak_angkasa(state: Node, pemain: CharacterBody2D) -> float:
	state.set("joystick_dir", Vector2.UP)
	pemain.set_meta("senjata_arah", Vector2.ZERO)
	pemain.velocity = Vector2.ZERO
	for i in 30:
		state.call("kemas_kini_fizik", 0.05)
	return pemain.velocity.length()

func _uji_sp() -> void:
	_kosong_inv()
	var pemain := ASTRO_SCENE.instantiate() as CharacterBody2D
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2(2000.0, 2000.0)
	await _tunggu(120)
	var sm = pemain.get_node_or_null("StateMachine")
	if sm == null:
		_semak(false, "SP: StateMachine wujud")
		return
	sm.set_physics_process(false)
	_kosong_inv()

	# BaseState tanpa jetpack: kelajuan normal, tidak terjejas.
	EquipAuroraRef.set_slot_items(pemain, {})
	sm.call("tukar_state", sm.get_node("BaseState"))
	await get_tree().process_frame
	var state_base = sm.get("state_sekarang")
	state_base.set("joystick_dir", Vector2.RIGHT)
	pemain.velocity = Vector2.ZERO
	state_base.call("kemas_kini_fizik", 0.05)
	var laju_base: float = pemain.velocity.length()
	var maks_base: float = float(state_base.get("max_speed"))
	_semak(absf(laju_base - maks_base) < 0.5,
		"SP1: BaseState tanpa jetpack kekal kelajuan normal (%.1f / %.1f)" % [laju_base, maks_base])

	# Angkasa: jetpack berdura = kelajuan asal penuh.
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await get_tree().process_frame
	var state_ang = sm.get("state_sekarang")
	var maks_ang: float = float(state_ang.get("max_speed"))
	_kosong_inv()
	EquipAuroraRef.set_slot_items(pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain, "backpack", 100)
	var laju_jet: float = _gerak_angkasa(state_ang, pemain)
	_semak(absf(laju_jet - maks_ang) < 0.5,
		"SP2: Angkasa + jetpack berdura = kelajuan asal (%.1f / %.1f)" % [laju_jet, maks_ang])

	# Angkasa tanpa jetpack = separuh kelajuan asal.
	EquipAuroraRef.set_slot_items(pemain, {})
	_kosong_inv()
	var laju_tanpa: float = _gerak_angkasa(state_ang, pemain)
	_semak(absf(laju_tanpa - maks_ang * 0.5) < 0.5,
		"SP3: Angkasa tanpa jetpack = separuh kelajuan (%.1f / %.1f)" % [laju_tanpa, maks_ang * 0.5])

	# Angkasa dengan jetpack durability 0 = separuh kelajuan asal.
	EquipAuroraRef.set_slot_items(pemain, {"backpack": ID_BACKPACK})
	EquipAuroraRef.set_dura(pemain, "backpack", 0)
	_kosong_inv()
	var laju_rosak: float = _gerak_angkasa(state_ang, pemain)
	_semak(absf(laju_rosak - maks_ang * 0.5) < 0.5,
		"SP4: Angkasa jetpack durability 0 = separuh kelajuan (%.1f / %.1f)" % [laju_rosak, maks_ang * 0.5])

	pemain.queue_free()
	await get_tree().process_frame

func _klien_uji(state: String, peralatan: Dictionary, dura: Dictionary) -> Dictionary:
	return {
		"jenis_sambungan": "ws", "ws": null, "enet_id": 0,
		"pos": Vector2.ZERO, "pos_dihantar": true, "lokasi": Vector2.ZERO,
		"nama": "UjiKelajuan", "state": state, "siap": true, "putus": false,
		"email": EMAIL, "dalam_kapal": false,
		"peralatan": peralatan, "peralatan_dura": dura,
		"tool_weapon": {}, "tool_weapon_dura": {},
		"aurora": 0, "equip_rev": 0,
	}

func _semak_server_kes(srv, proksi, state: String, peralatan: Dictionary,
		dura: Dictionary, dalam_kapal: bool, faktor_jangka: float,
		peratus_jangka: int, label: String) -> void:
	srv._klien[1]["state"] = state
	srv._klien[1]["peralatan"] = peralatan
	srv._klien[1]["peralatan_dura"] = dura
	srv._klien[1]["dalam_kapal"] = dalam_kapal
	srv.call("_kemas_kini_proksi_pemain")
	var faktor: float = float(proksi.get("faktor_kelajuan")) if proksi != null else -1.0
	var vital: Dictionary = srv.call("_vital_untuk", EMAIL)
	var peratus: int = int(vital.get("speed_peratus", -1))
	_semak(is_equal_approx(faktor, faktor_jangka) and peratus == peratus_jangka,
		"%s: proksi/servis kelajuan %.2f, speed_peratus %d" % [label, faktor_jangka, peratus_jangka])

func _uji_server() -> void:
	var srv = load("res://server/server.gd").new()
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiKelajuan"
	add_child(dunia)
	srv.set("_dunia", dunia)
	srv._klien = {1: _klien_uji("angkasa", {"backpack": ID_BACKPACK}, {"backpack": 100})}
	srv._vital_klien = {EMAIL: srv.call("_vital_lalai")}
	srv._inventori_klien = {EMAIL: []}
	srv._proksi_pemain.clear()
	srv.call("_kemas_kini_proksi_pemain")
	var proksi = srv._proksi_pemain.get("1")
	_semak(proksi != null, "MP0: proksi pemain dicipta")
	_semak_server_kes(srv, proksi, "angkasa",
		{"backpack": ID_BACKPACK}, {"backpack": 100}, false, 1.0, 100,
		"MP1: angkasa + jetpack berdura")
	_semak_server_kes(srv, proksi, "angkasa", {}, {}, false, 0.5, 50,
		"MP2: angkasa tanpa jetpack")
	_semak_server_kes(srv, proksi, "angkasa",
		{"backpack": ID_BACKPACK}, {"backpack": 0}, false, 0.5, 50,
		"MP3: angkasa jetpack durability 0")
	_semak_server_kes(srv, proksi, "base", {}, {}, false, 1.0, 100,
		"MP4: base tanpa jetpack kekal normal")
	_semak_server_kes(srv, proksi, "angkasa", {}, {}, true, 1.0, 100,
		"MP5: dalam kapal tanpa jetpack kekal normal")
	var proksi_sama = srv._proksi_pemain.get("1")
	_semak(proksi_sama == proksi,
		"MP6: proksi yang sama dikemas kini tanpa dicipta semula")
	for n in dunia.get_children():
		n.queue_free()
	dunia.queue_free()
	srv.free()

func _jalan() -> void:
	_semak_helper()
	await _uji_sp()
	_uji_server()
	print("HASIL KELAJUAN JETPACK: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
