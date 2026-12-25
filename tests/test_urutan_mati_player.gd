extends Node2D

## Ujian headless: urutan mati pemain (SP + logik server MP).
## - Equipment + Weapon/Tool drop ke beg di lokasi mati, tiada dibawa selepas mati.
## - HP sifar, kawalan dikunci, musuh tidak boleh cedera lagi.
## - Bunyi mati guna fail dalam repo dan dimainkan sekali.
## - Ikon tengkorak terapung di atas kepala dan kekal sepanjang state mati.
## - Pop-up "You Died" keluar selepas 1.5 saat tanpa skrin gelap/fade.
## - Butang kira detik 20 saat (disabled), kemudian jadi "Respawn" dan hanya
##   butang itu mencetuskan respawn ke platform.
## - Respawn pulihkan state normal; server MP pegang masa mati 1.5 saat.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipSuitRef := preload("res://scene/astro/EquipSuit.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const IKON_MATI_PATH := "res://assets/ui/ikon_mati.png"
const BUNYI_MATI_PATH := "res://audio/bunyi_player_mati.mp3"
const MASA_MATI := 1.5

var lulus: bool = true
var _pemain: CharacterBody2D = null

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _sedia_pemain(pos: Vector2, local: bool = true) -> CharacterBody2D:
	var p := PLAYER_SCENE.instantiate() as CharacterBody2D
	p.set_meta("local", local)
	add_child(p)
	p.global_position = pos
	p.set("is_processing_unhandled_input", true)
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.set_process_unhandled_input(false)
		sm.set_process_input(false)
	return p

func _senarai_beg_di(pos: Vector2) -> Array:
	var hasil: Array = []
	for b in get_tree().get_nodes_in_group("BegBarang"):
		if b is Node2D and is_instance_valid(b) and (b as Node2D).global_position.distance_to(pos) <= 1.0:
			hasil.append(b)
	return hasil

func _jumlah(senaraian: Array, id: String) -> int:
	var n := 0
	for e in senaraian:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n

func _uji_sp() -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("senarai_barang", [{"id": "item_0009", "nama": "Steel", "kuantiti": 2}])
	inv.set("_memulihkan", false)
	var pos := Vector2(321.0, 222.0)
	_pemain = _sedia_pemain(pos)
	var p := _pemain
	var hc = p.get_node("HealthComponent")
	var rc = p.get_node("RespawnComponent")
	hc.set("hp", 5)
	hc.set("is_dead", false)
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 0.05)
	EquipSuitRef.set_aktif(p, true)
	EquipAuroraRef.set_slot_items(p, {"head": "item_0039", "backpack": "item_0042"})
	EquipSenjataRef.set_slot_items(p, {
		"left_hand": "item_0045", "right_hand": "item_0043", "drone": "drone_ringan",
	})
	await get_tree().process_frame
	var sfx = get_node("/root/Sfx")
	var bait_bunyi: PackedByteArray = FileAccess.get_file_as_bytes(BUNYI_MATI_PATH)
	_semak(sfx.get("_aliran").has("mati")
		and str((sfx.get("_aliran") as Dictionary)["mati"].resource_path) == BUNYI_MATI_PATH
		and bait_bunyi.size() == 10087,
		"SP1: bunyi mati versi baharu didaftar daripada fail repo (%d bait)" % bait_bunyi.size())
	var giliran_sebelum: int = int((sfx.get("_giliran") as Dictionary).get("mati", 0))
	hc.call("take_damage", 99.0)
	_semak(int(hc.get("hp")) == 0 and bool(hc.get("is_dead")),
		"SP2: HP sifar dan state mati masuk sebaik mati")
	var giliran_selepas: int = int((sfx.get("_giliran") as Dictionary).get("mati", 0))
	var saiz_pool: int = ((sfx.get("_pemain") as Dictionary).get("mati", []) as Array).size()
	var dijangka := (giliran_sebelum + 1) % maxi(saiz_pool, 1)
	_semak(giliran_selepas == dijangka, "SP3: bunyi mati dimainkan sekali (%d -> %d)" % [giliran_sebelum, giliran_selepas])
	hc.call("take_damage", 5.0)
	hc.call("play_player_death_sequence")
	await get_tree().process_frame
	_semak(int(hc.get("hp")) == 0 and bool(hc.get("is_dead"))
		and int((sfx.get("_giliran") as Dictionary).get("mati", 0)) == giliran_selepas,
		"SP4: serangan/hp selepas mati diabaikan dan bunyi tidak berulang")
	_semak(not p.is_physics_processing() and not p.get_node("StateMachine").is_physics_processing()
		and not p.get_node("StateMachine").is_processing_unhandled_input(),
		"SP5: player tidak boleh gerak/tembak selepas mati")
	_semak(not EquipSuitRef.suit_aktif(p) and EquipAuroraRef.slot_items(p).is_empty()
		and EquipSenjataRef.slot_items(p).values().all(func(v): return str(v) == ""),
		"SP6: semua Equipment dan Weapon/Tool dikosongkan")
	_semak(EquipSenjataRef.tangan_untuk_aksi(p, "lombong") == ""
		and EquipSenjataRef.tangan_untuk_aksi(p, "harvest") == "",
		"SP7: mine/harvest tidak boleh dilakukan selepas mati")
	var beg_list := _senarai_beg_di(pos)
	_semak(beg_list.size() == 1, "SP8: satu beg di lokasi mati")
	if beg_list.size() == 1:
		var bg: Node = beg_list[0]
		_semak(bg.call("bilangan_simpanan", "item_0009") == 2
			and bg.call("bilangan_simpanan", EquipSuitRef.ID_SUIT) == 1
			and bg.call("bilangan_simpanan", "item_0039") == 1
			and bg.call("bilangan_simpanan", "item_0042") == 1
			and bg.call("bilangan_simpanan", "item_0045") == 1
			and bg.call("bilangan_simpanan", "item_0043") == 1
			and bg.call("bilangan_simpanan", "drone_ringan") == 1,
			"SP9: Equipment, Weapon/Tool dan inventori masuk beg di lokasi mati")
	var ikon = p.get_node_or_null("IkonMati")
	_semak(ikon != null and ikon.visible and ikon.texture != null
		and ikon.texture.resource_path == IKON_MATI_PATH
		and ikon.texture.get_size() == Vector2(256.0, 256.0),
		"SP10: ikon tengkorak terapung di atas kepala (256x256)")
	_semak(not bool(rc.get("_is_respawning")), "SP11: skrin respawn belum keluar sebelum 1.5 saat")
	await _tunggu(500)
	_semak(not bool(rc.get("_is_respawning")) and ikon != null and ikon.visible,
		"SP12: masih state mati pada 0.5 saat, ikon kekal")
	var skrin := await _tunggu_syarat(1800, func(): return bool(rc.get("_is_respawning")))
	_semak(skrin, "SP13: skrin respawn keluar selepas 1.5 saat")
	_semak(ikon != null and ikon.visible, "SP14: ikon tengkorak kekal semasa state mati")
	var btn_mati: Button = rc.get("_respawn_button") as Button
	var lbl_mati: Label = rc.get("_death_label") as Label
	_semak(rc.get("_black_screen") == null,
		"SP14a: tiada skrin gelap/fade semasa pop-up mati")
	_semak(lbl_mati != null and lbl_mati.text == "You Died"
		and btn_mati != null and btn_mati.disabled
		and btn_mati.text == "Respawn in 20s",
		"SP14b: pop-up You Died dengan butang kira detik 20 saat disabled")
	var bil_butang: int = 0
	var lapisan = rc.get("_canvas_layer")
	if is_instance_valid(lapisan):
		bil_butang = lapisan.find_children("*", "Button", true, false).size()
	_semak(bil_butang == 1, "SP14c: pop-up hanya ada satu butang (%d)" % bil_butang)
	var pos_mati: Vector2 = p.global_position
	rc.call("_on_respawn_pressed")
	await get_tree().process_frame
	_semak(bool(hc.get("is_dead")) and p.global_position.distance_to(pos_mati) <= 0.01
		and not p.is_physics_processing(),
		"SP14d: butang disabled tidak respawn dan kawalan kekal dikunci")
	await _tunggu(1100)
	_semak(is_instance_valid(btn_mati) and btn_mati.disabled
		and btn_mati.text.begins_with("Respawn in ")
		and btn_mati.text != "Respawn in 20s",
		"SP14d2: kira detik turun sendiri dari 20 saat (%s)" % btn_mati.text)
	# Percepat baki kira detik untuk ujian; teks mesti bertukar jadi Respawn.
	rc.set("_baki_kira_detik", 0.05)
	var sedia := await _tunggu_syarat(800, func(): return is_instance_valid(btn_mati) and not btn_mati.disabled and btn_mati.text == "Respawn")
	_semak(sedia, "SP14e: kira detik tamat -> butang jadi Respawn dan boleh ditekan")
	_semak(bool(hc.get("is_dead")) and bool(rc.get("_is_respawning")),
		"SP14f: selepas kira detik tamat pemain masih mati sehingga butang ditekan")
	_semak(not p.is_physics_processing() and not p.get_node("StateMachine").is_physics_processing(),
		"SP14g: kawalan masih dikunci sepanjang pop-up terbuka")
	btn_mati.pressed.emit()
	var pulih := await _tunggu_syarat(5000, func():
		return not bool(rc.get("_is_respawning")) and not bool(hc.get("is_dead")))
	_semak(pulih and int(hc.get("hp")) == int(hc.get("max_hp")),
		"SP15: respawn pulihkan HP dan state normal")
	_semak(p.global_position.distance_to(PlatformSpawn.POSISI_SPAWN) <= 0.5
		and p.global_position.distance_to(pos_mati) > 10.0,
		"SP15b: respawn keluar di platform, bukan lokasi mati (%s)" % str(p.global_position))
	_semak(ikon == null or not ikon.visible, "SP16: ikon tengkorak hilang selepas respawn")
	_semak(rc.get("_canvas_layer") == null and rc.get("_respawn_button") == null,
		"SP16b: pop-up mati ditutup selepas respawn")
	_semak(p.is_physics_processing() and p.get_node("StateMachine").is_physics_processing()
		and p.get_node("StateMachine").is_processing_unhandled_input(),
		"SP17: player boleh gerak semula selepas respawn")
	for b in beg_list:
		if is_instance_valid(b):
			b.queue_free()
	p.queue_free()
	await get_tree().process_frame

func _uji_mp_klien() -> void:
	var pos := Vector2(511.0, 411.0)
	_pemain = _sedia_pemain(pos)
	var p := _pemain
	var hc = p.get_node("HealthComponent")
	var rc = p.get_node("RespawnComponent")
	hc.set("rangkaian", true)
	hc.set("hp", 10)
	rc.set("fade_out_duration", 0.05)
	rc.set("fade_in_duration", 0.05)
	EquipAuroraRef.set_slot_items(p, {"head": "item_0039"})
	EquipSenjataRef.set_slot_items(p, {"right_hand": "item_0045"})
	# Klien MP mati: baki_mati daripada server 0.9 s.
	hc.call("pakai_hp_server", 0, true, 0.9)
	_semak(int(hc.get("hp")) == 0 and bool(hc.get("is_dead")), "MP1: klien MP masuk state mati, HP sifar")
	var ikon = p.get_node_or_null("IkonMati")
	_semak(ikon != null and ikon.visible, "MP2: ikon tengkorak klien MP dipaparkan")
	_semak(EquipAuroraRef.slot_items(p).is_empty() and EquipSenjataRef.tangan_untuk_aksi(p, "lombong") == "",
		"MP3: equipment/weapon klien MP dikosongkan serta-merta")
	await _tunggu(400)
	_semak(not bool(rc.get("_is_respawning")), "MP4: skrin respawn ikut baki_mati server")
	var skrin := await _tunggu_syarat(1000, func(): return bool(rc.get("_is_respawning")))
	_semak(skrin, "MP5: pop-up mati keluar selepas baki_mati tamat")
	var btn_mp: Button = rc.get("_respawn_button") as Button
	var lbl_mp: Label = rc.get("_death_label") as Label
	_semak(rc.get("_black_screen") == null and lbl_mp != null and lbl_mp.text == "You Died"
		and btn_mp != null and btn_mp.disabled and btn_mp.text == "Respawn in 20s",
		"MP5b: pop-up MP tiada skrin gelap, teks You Died dan kira detik 20 disabled")
	rc.call("_on_respawn_pressed")
	await get_tree().process_frame
	_semak(bool(hc.get("is_dead")) and bool(rc.get("_is_respawning")),
		"MP5c: butang disabled MP tidak respawn")
	rc.set("_baki_kira_detik", 0.05)
	var sedia_mp := await _tunggu_syarat(800, func(): return is_instance_valid(btn_mp) and not btn_mp.disabled and btn_mp.text == "Respawn")
	_semak(sedia_mp, "MP5d: kira detik MP tamat -> butang Respawn aktif")
	btn_mp.pressed.emit()
	await _tunggu_syarat(800, func(): return p.global_position.distance_to(PlatformSpawn.POSISI_SPAWN) <= 0.5)
	_semak(p.global_position.distance_to(PlatformSpawn.POSISI_SPAWN) <= 0.5
		and p.is_physics_processing(),
		"MP5e: butang Respawn MP hantar pemain ke platform dan buka kawalan")
	hc.call("pakai_hp_server", int(hc.get("max_hp")), false, 0.0)
	_semak(not bool(hc.get("is_dead")) and (ikon == null or not ikon.visible),
		"MP6: respawn MP pulihkan state dan buang ikon tengkorak")
	p.queue_free()
	await get_tree().process_frame

func _uji_server_mp() -> void:
	var emel := "mati.urutan@shootingstar.test"
	var srv = load("res://server/server_kapal.gd").new()
	add_child(srv)
	var pos := Vector2(400.0, 420.0)
	srv.set("_klien", {1: {"email": emel, "siap": false, "pos": pos,
		"pos_dihantar": false, "suit": true, "aurora": 0,
		"peralatan": {"head": "item_0039", "backpack": "item_0042"},
		"tool_weapon": {"left_hand": "item_0045", "right_hand": "item_0043", "drone": "drone_ringan"},
		"dalam_kapal": false, "kapal_id": 0, "state": "base", "lombong": {}}})
	srv.set("_vital_klien", {})
	srv.set("_inventori_klien", {emel: [
		{"id": "item_0009", "nama": "Steel", "kuantiti": 2},
	]})
	srv.set("_beg", {})
	var v: Dictionary = srv.call("_vital_email", emel)
	srv.call("_vital_terapkan_kerosakan", 1, emel, v, {"jumlah": 100.0})
	_semak(bool(v.get("mati", false)) and int(v.get("hp", -1)) == 0
		and int(v.get("masa_mati", 0)) > 0,
		"SV1: server MP rekod state mati, HP 0 dan masa mati")
	var baki: float = float((srv.call("_vital_untuk", emel) as Dictionary).get("baki_mati", 0.0))
	_semak(baki > 0.0 and baki <= MASA_MATI, "SV2: server hantar baki_mati 1.5 saat (%.2f)" % baki)
	var klien: Dictionary = (srv.get("_klien") as Dictionary)[1]
	_semak(not bool(klien.get("suit", true)) and (klien.get("peralatan", {}) as Dictionary).is_empty()
		and (klien.get("tool_weapon", {}) as Dictionary).is_empty(),
		"SV3: server kosongkan semua equipment dan weapon/tool sebaik mati")
	var semua_beg: Array = []
	for id_b in (srv.get("_beg") as Dictionary).keys():
		var b = (srv.get("_beg") as Dictionary)[id_b]
		if typeof(b) == TYPE_DICTIONARY:
			semua_beg.append_array(b.get("simpanan", []))
	_semak(_jumlah(semua_beg, "item_0009") == 2
		and _jumlah(semua_beg, EquipSuitRef.ID_SUIT) == 1
		and _jumlah(semua_beg, "item_0039") == 1
		and _jumlah(semua_beg, "item_0042") == 1
		and _jumlah(semua_beg, "item_0045") == 1
		and _jumlah(semua_beg, "item_0043") == 1
		and _jumlah(semua_beg, "drone_ringan") == 1,
		"SV4: beg server MP ada inventori + semua Equipment + Weapon/Tool")
	srv.call("_vital_respawn", 1, {})
	_semak(bool(v.get("mati", false)) and int(v.get("hp", -1)) == 0,
		"SV5: server tolak respawn sebelum 1.5 saat")
	await _tunggu(1600)
	_semak(float(srv.call("_baki_mati_vital", v)) <= 0.0, "SV6: masa mati server tamat selepas 1.5 saat")
	srv.call("_vital_respawn", 1, {})
	_semak(not bool(v.get("mati", true)) and int(v.get("hp", -1)) == int(v.get("max_hp", 1))
		and int(v.get("masa_mati", -1)) == 0,
		"SV7: server benarkan respawn selepas 1.5 saat dan pulihkan HP")
	srv.queue_free()
	await get_tree().process_frame

func _jalan() -> void:
	await _uji_sp()
	await _uji_mp_klien()
	await _uji_server_mp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)

func _ready() -> void:
	call_deferred("_jalan")
