extends Node2D

## Ujian regresi tembakan jarak dekat TheAquaHusk (SP & MP):
## - Pemain dalam gelap boleh tembak husk ber-Penghalang (layer 16) pada
##   jarak dekat (<= 32 px) dengan Flashlight atau lampu Gun + satu tangan kosong.
## - Tanpa Flashlight/lampu Gun, jarak dekat masih ditolak dalam gelap.
## - Husk menembak lendir pada jarak dekat (had minimum lalai 0) dan lendir kena pemain.
## - Server MP guna logik suluhan dan _gun_shot yang sama; husk mod server guna
##   skrip HuskLurker yang sama (tiada AI berasingan di klien).

const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const ID_GUN := "item_0043"
const ID_FLASHLIGHT := "item_0047"
const POS_PEMAIN := Vector2(200.0, 200.0)

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK
	func close(_kod: int = 1000, _sebab: String = "") -> void:
		pass
	func poll() -> void:
		pass
	func get_available_packet_count() -> int:
		return 0

class MobUji extends CharacterBody2D:
	var jenis: int = JenisMob.Jenis.AGGRESSIVE
	var hp: int = 10
	var max_hp: int = 10
	var is_dying: bool = false
	var sedang_mati: bool = false
	func _ready() -> void:
		collision_layer = 128
		collision_mask = 0
		add_to_group("enemy")
		var cs := CollisionShape2D.new()
		var bulat := CircleShape2D.new()
		bulat.radius = 9.0
		cs.shape = bulat
		add_child(cs)
	func take_damage(jumlah: float) -> void:
		hp = maxi(0, hp - int(round(jumlah)))

class PemainLendir extends CharacterBody2D:
	var hp: int = 10
	var kena: int = 0
	var id_lapisan_kawasan: int = 1
	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		add_to_group("Player")
		set_meta("local", true)
		var bentuk := CollisionShape2D.new()
		var kapsul := CapsuleShape2D.new()
		kapsul.radius = 6.0
		kapsul.height = 18.0
		bentuk.shape = kapsul
		add_child(bentuk)
	func take_damage(jumlah: float) -> void:
		hp -= int(jumlah)
		kena += 1

var lulus: bool = true


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _tunggu_fizik(n: int = 1) -> void:
	for _i in n:
		await get_tree().physics_frame


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _buat_kawasan() -> Node2D:
	var kaw := KAWASAN_SCRIPT.new() as Node2D
	add_child(kaw)
	kaw.set_process(false)
	return kaw


func _buat_pemain_astro(pos: Vector2) -> Node2D:
	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	add_child(p)
	# Pemain dalam kawasan gelap TheAquaHusk guna ID lapisan 1.
	p.set("id_lapisan_kawasan", 1)
	p.global_position = pos
	p.rotation = 0.0
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	var spr := p.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	return p


func _buat_pemain_lendir(pos: Vector2) -> PemainLendir:
	var p := PemainLendir.new()
	p.name = "PemainLendirUji"
	add_child(p)
	p.global_position = pos
	return p


func _buat_husk(pos: Vector2, aktif_fizik: bool = false) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	# Husk ujian di kawasan gelap dianggap mob TheAquaHusk (ID lapisan 1).
	husk.add_to_group("MobTheAquaHusk")
	add_child(husk)
	husk.global_position = pos
	husk.set("zona_batas", Rect2(-9000.0, -9000.0, 18000.0, 18000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 220.0)
	husk.set("jarak_tembak", 150.0)
	husk.set("jarak_berhenti", 80.0)
	husk.set("cooldown_tembak", 0.15)
	husk.set("jarak_min_tembak", 0.0)
	husk.set("wander_speed", 0.0)
	husk.set("crawl_speed", 0.0)
	husk.set("approach_wall_speed", 0.0)
	husk.set("chase_speed", 0.0)
	husk.set("home_speed", 0.0)
	husk.set("max_hp", 10)
	husk.set("hp", 10)
	if not aktif_fizik:
		husk.set_physics_process(false)
		husk.set_process(false)
	return husk


func _tambah_penghalang(m: Node2D) -> void:
	# Tiru Penghalang pejal husk sebenar: StaticBody2D layer 16, anak kepada mob.
	var p := StaticBody2D.new()
	p.name = "Penghalang"
	p.collision_layer = 16
	p.collision_mask = 0
	var cs := CollisionShape2D.new()
	var bulat := CircleShape2D.new()
	bulat.radius = 9.0
	cs.shape = bulat
	p.add_child(cs)
	m.add_child(p)


func _bil_lendir() -> int:
	var n := 0
	for anak in get_children():
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("/HuskLurker/lendir.gd"):
			n += 1
	return n


func _buang_lendir() -> void:
	for anak in get_children():
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("/HuskLurker/lendir.gd"):
			anak.queue_free()
	await _tunggu_fizik(3)


func _bil_peluru() -> int:
	var n := 0
	for anak in get_children():
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("DroneBullet.gd"):
			n += 1
	return n


func _buang_peluru() -> void:
	for anak in get_children():
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("DroneBullet.gd"):
			anak.queue_free()
	await _tunggu(30)


func _ada_gun_shot(ws: WsPalsu) -> bool:
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "gun_shot":
			return true
	return false


func _bersih_gun(klien: Dictionary) -> void:
	klien.erase("gun_tangan")
	klien.erase("gun_reload_sampai")
	klien.erase("gun_reload_tertunda")


func _tick_sampai_kesan(srv, mob: MobUji, hp_awal: int) -> void:
	for _i in 40:
		srv.call("_tick_drone_peluru", 0.02)
		if mob.hp < hp_awal or (srv.get("_drone_peluru") as Array).is_empty():
			break


func _muncung_pistol(pemain: Node2D) -> Vector2:
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null and pistol.has_method("posisi_muncung"):
		var mv = pistol.call("posisi_muncung")
		if mv is Vector2:
			return mv as Vector2
	return pemain.global_position


func _uji_sp_pemain() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var kaw := _buat_kawasan()
	var pemain := _buat_pemain_astro(POS_PEMAIN)
	EquipRef.set_slot_items(pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	var spr := pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(100)
	kaw.call("_kemas_kini", 0.05)
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var husk := _buat_husk(POS_PEMAIN + Vector2(0.0, 12.0))
	husk.set("jarak_tembak", -1.0)
	await _tunggu_fizik(3)
	kaw.call("_kemas_kini", 0.05)
	var penghalang := husk.get_node_or_null("Penghalang") as StaticBody2D
	_semak(penghalang != null and penghalang.collision_layer == 16,
		"SP1: husk uji ada Penghalang layer 16")
	var muncung: Vector2 = _muncung_pistol(pemain)
	_semak(SuluhanRef.tembakan_boleh_mengenai(pemain, husk, "left_hand"),
		"SP2: Flashlight menyuluh husk ber-Penghalang pada jarak dekat 12 px")
	_semak(GunAutoFireRef.cari_sasaran(pemain, 150.0, 90.0, muncung, [], "left_hand") == husk,
		"SP3: auto-aim pilih husk jarak dekat dalam gelap")
	var tembak_ok: bool = false
	if pistol != null:
		tembak_ok = bool(pistol.call("_tembak_pistol", pemain, pistol, husk))
	var kena: bool = await _tunggu_syarat(900, func(): return int(husk.get("hp")) < 10)
	_semak(tembak_ok and kena and int(husk.get("hp")) == 9,
		"SP4: tembakan pemain jarak dekat 12 px kena husk (HP 10 -> %d)" % int(husk.get("hp")))
	await _buang_peluru()
	# Pelbagai jarak dekat dengan Flashlight + satu tangan kosong.
	var mengunci: bool = true
	for d in [8.0, 16.0, 20.0, 30.0]:
		husk.global_position = POS_PEMAIN + Vector2(0.0, float(d))
		await _tunggu_fizik(2)
		kaw.call("_kemas_kini", 0.05)
		if not SuluhanRef.tembakan_boleh_mengenai(pemain, husk, "left_hand") \
				or GunAutoFireRef.cari_sasaran(pemain, 150.0, 90.0, muncung, [], "left_hand") != husk:
			mengunci = false
	_semak(mengunci, "SP5: suluhan dan auto-aim berjaya pada jarak 8/16/20/30 px")
	# Lampu Gun kanan + tangan kiri kosong.
	EquipRef.set_slot_items(pemain, {"right_hand": ID_GUN},
		{"right_hand": {"id": ID_GUN, "durability": 100, "lamp": true}})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(100)
	kaw.call("_kemas_kini", 0.05)
	pistol = pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	husk.global_position = POS_PEMAIN + Vector2(0.0, 12.0)
	await _tunggu_fizik(3)
	kaw.call("_kemas_kini", 0.05)
	_semak(str(kaw.get("_sumber_jenis")) == "gun" \
			and SuluhanRef.tembakan_boleh_mengenai(pemain, husk, "right_hand"),
		"SP6: lampu Gun kanan menyuluh husk jarak dekat 12 px")
	husk.set("hp", 10)
	var ok_gun: bool = false
	if pistol != null:
		ok_gun = bool(pistol.call("_tembak_pistol", pemain, pistol, husk))
	var kena_gun: bool = await _tunggu_syarat(900, func(): return int(husk.get("hp")) < 10)
	_semak(ok_gun and kena_gun and int(husk.get("hp")) == 9,
		"SP7: tembakan lampu Gun jarak dekat kena husk (HP 10 -> %d)" % int(husk.get("hp")))
	await _buang_peluru()
	# Tanpa Flashlight/lampu Gun: peraturan gelap kekal.
	EquipRef.set_slot_items(pemain, {"right_hand": ID_GUN},
		{"right_hand": {"id": ID_GUN, "durability": 100}})
	await _tunggu(100)
	kaw.call("_kemas_kini", 0.05)
	husk.global_position = POS_PEMAIN + Vector2(0.0, 12.0)
	await _tunggu_fizik(2)
	kaw.call("_kemas_kini", 0.05)
	pistol = pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var tanpa_cahaya_ok: bool = not SuluhanRef.tembakan_boleh_mengenai(pemain, husk, "right_hand")
	if pistol != null:
		tanpa_cahaya_ok = tanpa_cahaya_ok and not bool(pistol.call("_tembak_pistol", pemain, pistol, husk))
	_semak(tanpa_cahaya_ok,
		"SP8: jarak dekat tanpa Flashlight/lampu Gun masih tidak boleh menembak dalam gelap")
	husk.queue_free()
	pemain.queue_free()
	kaw.queue_free()
	await _tunggu_fizik(3)


func _uji_sp_husk() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var husk := _buat_husk(Vector2(0.0, 0.0), false)
	await _tunggu_fizik(2)
	var pemain := _buat_pemain_lendir(Vector2(12.0, 0.0))
	await _tunggu_fizik(2)
	_semak(is_equal_approx(float(husk.get("jarak_min_tembak")), 0.0),
		"SP9: jarak minimum tembak husk lalai 0 px")
	var semua_jarak: bool = true
	for d in [8.0, 12.0, 30.0, 55.0, 80.0]:
		pemain.global_position = husk.global_position + Vector2(float(d), 0.0)
		await _tunggu_fizik(1)
		husk.set("cooldown_lendir", 0.0)
		var n0: int = _bil_lendir()
		husk.call("_tembak_lendir", pemain)
		if _bil_lendir() != n0 + 1 or float(husk.get("cooldown_lendir")) <= 0.0:
			semua_jarak = false
		await _buang_lendir()
	_semak(semua_jarak, "SP10: husk tembak lendir pada jarak dekat dan normal (8/12/30/55/80 px)")
	pemain.global_position = husk.global_position + Vector2(12.0, 0.0)
	pemain.set("kena", 0)
	await _tunggu_fizik(1)
	husk.set("cooldown_lendir", 0.0)
	husk.call("_tembak_lendir", pemain)
	var kena: bool = await _tunggu_syarat(800, func(): return int(pemain.get("kena")) > 0)
	_semak(kena, "SP11: lendir husk jarak dekat 12 px kena pemain")
	await _buang_lendir()
	husk.queue_free()
	pemain.queue_free()
	await _tunggu_fizik(3)


func _uji_server_pemain() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	var dunia := Node2D.new()
	dunia.name = "DuniaDekatUji"
	add_child(dunia)
	var kaw := _buat_kawasan()
	kaw.reparent(dunia)
	kaw.position = Vector2.ZERO
	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws := WsPalsu.new()
	var email := "dekat.mp@shootingstar.test"
	var klien := {
		"email": email, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"pos": POS_PEMAIN, "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {"left_hand": ID_GUN, "right_hand": ID_FLASHLIGHT},
		"tool_weapon_dura": {"left_hand": 100, "right_hand": 100},
		"tool_weapon_uid": {}, "tool_weapon_upgrade": {}, "equip_rev": 0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	var mob := MobUji.new()
	mob.name = "MobDekatUji"
	mob.hp = 10
	mob.max_hp = 10
	mob.set_meta("id_net", 1)
	dunia.add_child(mob)
	mob.global_position = POS_PEMAIN + Vector2(0.0, 12.0)
	_tambah_penghalang(mob)
	await _tunggu(60)
	var muncung_klien := POS_PEMAIN + Vector2(7.0, 2.45)
	var semua_jarak: bool = true
	for d in [8.0, 12.0, 20.0, 30.0, 50.0]:
		mob.global_position = POS_PEMAIN + Vector2(0.0, float(d))
		await _tunggu(30)
		if not SuluhanRef.server_tembakan_boleh(srv, 1, mob.global_position, "left_hand", muncung_klien):
			semua_jarak = false
	_semak(semua_jarak,
		"MP1: server benarkan suluhan Flashlight jarak dekat dan normal (8/12/20/30/50 px)")
	mob.global_position = POS_PEMAIN + Vector2(0.0, 12.0)
	mob.hp = 10
	await _tunggu(40)
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": muncung_klien.x, "dy": muncung_klien.y,
		"tangan": "left_hand"})
	var ditembak: bool = _ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty()
	_tick_sampai_kesan(srv, mob, 10)
	_semak(ditembak and mob.hp == 9,
		"MP2: server terima gun_shot Flashlight jarak dekat 12 px -> peluru + HP 10 -> %d" % mob.hp)
	# Lampu Gun kanan + tangan kiri kosong pada jarak dekat.
	klien["tool_weapon"] = {"right_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100}
	_bersih_gun(klien)
	mob.hp = 10
	await _tunggu(40)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": POS_PEMAIN.x - 8.3, "dy": POS_PEMAIN.y + 2.57,
		"tangan": "right_hand"})
	ditembak = _ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty()
	_tick_sampai_kesan(srv, mob, 10)
	_semak(ditembak and mob.hp == 9,
		"MP3: server terima gun_shot lampu Gun jarak dekat 12 px -> peluru + HP 10 -> %d" % mob.hp)
	# Tanpa sumber cahaya: tetap ditolak.
	klien["tool_weapon"] = {"left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {"left_hand": 100}
	_bersih_gun(klien)
	mob.hp = 10
	await _tunggu(40)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": muncung_klien.x, "dy": muncung_klien.y,
		"tangan": "left_hand"})
	_semak(not _ada_gun_shot(ws) and (srv.get("_drone_peluru") as Array).is_empty() and mob.hp == 10,
		"MP4: server tetap tolak tembakan jarak dekat tanpa Flashlight/lampu Gun")
	srv.queue_free()
	dunia.queue_free()
	await _tunggu_fizik(3)


func _uji_mp_husk() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	var pemain := _buat_pemain_lendir(Vector2(512.0, 500.0))
	var husk := _buat_husk(Vector2(500.0, 500.0), true)
	await _tunggu_fizik(2)
	var n0: int = _bil_lendir()
	var menembak: bool = await _tunggu_syarat(900, func(): return _bil_lendir() > n0)
	_semak(menembak, "MP5: husk mod server tembak lendir pada pemain jarak dekat 12 px melalui AI")
	var kena: bool = await _tunggu_syarat(900, func(): return int(pemain.get("kena")) > 0)
	_semak(kena, "MP6: lendir husk mod server jarak dekat kena pemain")
	await _buang_lendir()
	husk.queue_free()
	pemain.queue_free()
	NetworkManager.mod_server = false
	await _tunggu_fizik(3)


func _jalan() -> void:
	await _uji_sp_pemain()
	await _uji_sp_husk()
	await _uji_server_pemain()
	await _uji_mp_husk()
	print("HASIL_TEMBAK_JARAK_DEKAT=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
