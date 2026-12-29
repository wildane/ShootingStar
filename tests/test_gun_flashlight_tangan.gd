extends Node2D

## Ujian regresi Gelap TheAquaHusk + dua tangan (SP & server MP):
## - Gun berlampu boleh menembak husk dalam suluhan lampunya sendiri.
## - Flashlight di satu tangan + Gun biasa di tangan lain masih menembak.
## - Dua Gun, dan tanpa lampu/luar suluhan tetap ditolak.
## - Harvest/lombong dalam gelap tetap disekat.

const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const ID_GUN := "item_0043"
const ID_FLASHLIGHT := "item_0047"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const SCENE_GUN := "res://scene/Item/0043Pistol/0043Pistol.tscn"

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
		bulat.radius = 10.0
		cs.shape = bulat
		add_child(cs)
	func take_damage(jumlah: float) -> void:
		hp = maxi(0, hp - int(round(jumlah)))

var lulus: bool = true
var _kaw: Node2D = null
var _pemain: Node2D = null


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	call_deferred("_jalan")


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


func _buat_kawasan() -> Node2D:
	var kaw := KAWASAN_SCRIPT.new() as Node2D
	add_child(kaw)
	kaw.set_process(false)
	return kaw


func _buat_pemain(pos: Vector2) -> Node2D:
	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	p.rotation = 0.0
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	var spr := p.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	return p


func _buat_mob(pos: Vector2, hp: int = 10) -> MobUji:
	var m := MobUji.new()
	m.hp = hp
	m.max_hp = hp
	add_child(m)
	m.global_position = pos
	return m


func _kemas_kawasan(delta: float = 0.05) -> void:
	if _kaw != null and is_instance_valid(_kaw):
		_kaw.call("_kemas_kini", delta)


func _data_gun_lampu() -> Dictionary:
	return {
		"id": ID_GUN, "nama": "Basic EVA Blaster",
		"ikon_path": IKON_GUN, "scene_path": SCENE_GUN, "kuantiti": 1,
		"durability": 100, "lamp": true, "uid": "gun-lampu-uji",
	}


func _senarai_peluru() -> Array:
	var hasil: Array = []
	for anak in get_children():
		if anak is Area2D and anak.get_script() != null \
				and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
			hasil.append(anak)
	return hasil


func _bil_peluru() -> int:
	return _senarai_peluru().size()


# ==========================================================
# SP
# ==========================================================
func _uji_sp_dua_tangan() -> void:
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)

	# Klien MP tempatan: cabang NetworkManager.aktif terima tembakan Gun kiri.
	NetworkManager.aktif = true
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	var spr_mp := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr_mp != null:
		spr_mp.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var pistol_mp := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol_mp != null:
		pistol_mp.set_process(false)
	var mob_mp := _buat_mob(Vector2(200.0, 270.0), 10)
	mob_mp.set_meta("id_server", 1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mp_tembak: bool = false
	if pistol_mp != null:
		mp_tembak = bool(pistol_mp.call("_tembak_pistol", _pemain, pistol_mp, mob_mp))
	_semak(mp_tembak and _bil_peluru() == 0,
		"SP0: klien MP Flashlight kanan + Gun kiri lulus semakan tembakan (hantar gun_shot)")
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	mob_mp.queue_free()
	await _tunggu(60)

	# Flashlight kanan + Gun kiri: pistol di tangan kiri mesti menembak.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(EquipRef.tangan_senjata_aktif(_pemain) == "left_hand"
			and pistol != null and bool(pistol.get("_aktif"))
			and str(pistol.get("_tangan_tetap")) == "left_hand",
		"SP1: Flashlight kanan + Gun kiri -> pistol aktif di tangan kiri")
	var mob := _buat_mob(Vector2(200.0, 270.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	_semak(bool(_kaw.call("disuluh_flashlight", mob.global_position)),
		"SP2: Flashlight kanan menyuluh mob bawah")
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0, pistol.global_position) == mob,
		"SP3: auto-aim dapat sasaran untuk Gun kiri")
	var auto_kena: bool = await _tunggu_syarat(900, func(): return mob.hp < 10 or _bil_peluru() >= 1)
	_semak(auto_kena,
		"SP3b: proses auto-fire Gun kiri dengan Flashlight kanan menembak")
	mob.hp = 10
	for p in _senarai_peluru():
		p.queue_free()
	await _tunggu(30)
	var tembak_ok: bool = false
	if pistol != null:
		tembak_ok = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob))
	_semak(tembak_ok and _bil_peluru() >= 1,
		"SP4: _tembak_pistol Gun kiri dengan Flashlight kanan cipta peluru")
	# Auto-fire proses: peluru kena dan HP mob turun.
	var hp_awal: int = mob.hp
	var kena: bool = await _tunggu_syarat(900, func(): return mob.hp < hp_awal)
	_semak(kena and mob.hp < hp_awal,
		"SP5: peluru Gun kiri beri damage (HP %d -> %d)" % [hp_awal, mob.hp])
	pistol.set_process(false)
	for p in _senarai_peluru():
		p.queue_free()
	mob.queue_free()
	await _tunggu(60)

	# Kes terbalik: Gun kanan + Flashlight kiri.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_FLASHLIGHT})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	pistol = _pemain.get_node_or_null("Pistol") as Node2D
	var mob2 := _buat_mob(Vector2(200.0, 270.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var ok_balik: bool = false
	if pistol != null:
		ok_balik = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob2))
	_semak(EquipRef.tangan_senjata_aktif(_pemain) == "right_hand" and ok_balik
			and _bil_peluru() >= 1,
		"SP6: Gun kanan + Flashlight kiri masih menembak (peluru dicipta)")
	for p in _senarai_peluru():
		p.queue_free()
	mob2.queue_free()
	await _tunggu(60)

	# Dua Gun di luar kawasan gelap: kedua-dua pistol boleh menembak.
	_pemain.global_position = Vector2(1000.0, 1000.0)
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_GUN})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var kanan := _pemain.get_node_or_null("Pistol") as Node2D
	var kiri := _pemain.get_node_or_null("PistolKiri") as Node2D
	var mob3 := _buat_mob(Vector2(1000.0, 1070.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ok_kanan: bool = kanan != null and bool(kanan.call("_tembak_pistol", _pemain, kanan, mob3))
	var ok_kiri: bool = kiri != null and bool(kiri.call("_tembak_pistol", _pemain, kiri, mob3))
	_semak(kanan != null and kiri != null and bool(kanan.get("_aktif"))
			and bool(kiri.get("_aktif")) and ok_kanan and ok_kiri
			and _bil_peluru() >= 2,
		"SP7: dua Gun menembak dengan peluru masing-masing")
	for p in _senarai_peluru():
		p.queue_free()
	mob3.queue_free()
	_pemain.global_position = Vector2(200.0, 200.0)
	await _tunggu(60)


func _uji_sp_gun_lampu() -> void:
	# Gun berlampu kanan dalam gelap: lampu sendiri jadi suluhan tembakan.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN}, {"right_hand": _data_gun_lampu()})
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(bool(_kaw.get("lampu_menyala")) and str(_kaw.get("_sumber_jenis")) == "gun"
			and str(_kaw.get("_tangan_lampu_gun")) == "right_hand",
		"SP8: Gun berlampu menyalakan lampu kawasan (sumber gun kanan)")
	var mob := _buat_mob(Vector2(200.0, 270.0), 10)
	var mob_luar := _buat_mob(Vector2(120.0, 200.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	_semak(bool(_kaw.call("disuluh_flashlight", mob.global_position)),
		"SP9: kon lampu Gun menyuluh mob bawah")
	_semak(not bool(_kaw.call("disuluh_flashlight", mob_luar.global_position)),
		"SP9b: mob sisi kiri luar kon lampu Gun tidak disuluh")
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0, pistol.global_position, [], "right_hand") == mob,
		"SP10: auto-aim dapat mob dalam kon lampu Gun")
	_semak(GunAutoFireRef.tembak_sp(_pemain, mob_luar, pistol) == null,
		"SP11: tembakan ke mob luar kon lampu Gun miss")
	var ok_tembak: bool = false
	var hp_awal: int = mob.hp
	if pistol != null:
		ok_tembak = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob))
	_semak(ok_tembak and _bil_peluru() >= 1,
		"SP12: _tembak_pistol dengan lampu Gun berjaya cipta peluru")
	var kena: bool = await _tunggu_syarat(900, func(): return mob.hp < hp_awal)
	_semak(kena and mob.hp < hp_awal,
		"SP13: peluru lampu Gun beri damage (HP %d -> %d)" % [hp_awal, mob.hp])
	# Harvest/lombong tetap disekat walaupun lampu Gun menghidupkan kon.
	_semak(SuluhanRef.aksi_disekat_gelap(_pemain, mob.global_position),
		"SP14: harvest/lombong kekal disekat dalam gelap walaupun lampu Gun menyala")
	if pistol != null:
		pistol.set_process(false)
	for p in _senarai_peluru():
		p.queue_free()
	mob.queue_free()
	mob_luar.queue_free()
	await _tunggu(60)

	# Dua Gun: lampu pada Gun kanan tidak boleh buat Gun biasa kiri menembak.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_GUN},
		{"right_hand": _data_gun_lampu(), "left_hand": {"id": ID_GUN, "nama": "Basic EVA Blaster",
			"ikon_path": IKON_GUN, "scene_path": SCENE_GUN, "kuantiti": 1, "durability": 100}})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var kiri := _pemain.get_node_or_null("PistolKiri") as Node2D
	var mob2 := _buat_mob(Vector2(200.0, 270.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var kiri_ok: bool = false
	if kiri != null:
		kiri_ok = bool(kiri.call("_tembak_pistol", _pemain, kiri, mob2))
	_semak(not kiri_ok,
		"SP15: Gun biasa kiri tidak boleh menembak guna lampu Gun kanan")
	pistol = _pemain.get_node_or_null("Pistol") as Node2D
	var kanan_ok: bool = false
	if pistol != null:
		kanan_ok = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob2))
	_semak(kanan_ok,
		"SP16: Gun berlampu kanan sendiri masih boleh menembak")
	for p in _senarai_peluru():
		p.queue_free()
	mob2.queue_free()
	await _tunggu(60)
	_kaw.queue_free()
	_pemain.queue_free()
	await _tunggu(60)


# ==========================================================
# SERVER MP
# ==========================================================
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
	for i in 40:
		srv.call("_tick_drone_peluru", 0.02)
		if mob.hp < hp_awal or (srv.get("_drone_peluru") as Array).is_empty():
			break


func _uji_server() -> void:
	var email := "gun.tangan@shootingstar.test"
	var dunia := Node2D.new()
	dunia.name = "DuniaUji"
	add_child(dunia)
	_kaw = _buat_kawasan()
	_kaw.reparent(dunia)
	_kaw.position = Vector2.ZERO
	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws := WsPalsu.new()
	var klien := {
		"email": email, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"pos": Vector2(200.0, 200.0), "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {"left_hand": ID_GUN, "right_hand": ID_FLASHLIGHT},
		"tool_weapon_dura": {}, "tool_weapon_uid": {}, "tool_weapon_upgrade": {},
		"equip_rev": 0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	var mob := MobUji.new()
	mob.name = "MobTanganUji"
	mob.hp = 10
	mob.max_hp = 10
	mob.set_meta("id_net", 1)
	dunia.add_child(mob)
	mob.global_position = Vector2(200.0, 270.0)
	await _tunggu(40)

	# Flashlight kanan + Gun kiri: gun_shot tangan kiri mesti diterima.
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP1: Flashlight kanan + Gun kiri -> server terima gun_shot tangan kiri")
	_tick_sampai_kesan(srv, mob, 10)
	_semak(mob.hp == 9,
		"MP2: peluru Gun kiri beri damage dalam gelap (HP 10 -> %d)" % mob.hp)

	# Mob dekat tepi kon kanan (hanya kon Flashlight kanan meliputi, bukan kiri).
	mob.hp = 10
	mob.global_position = Vector2(165.0, 270.0)
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, mob.global_position, "left_hand"),
		"MP2b: server terima sasaran tepi kon Flashlight kanan + Gun kiri")
	# Pemain menghadap kanan: kon kanan mesti ikut orientasi yang sama.
	klien["rot_visual"] = -PI * 0.5
	mob.global_position = Vector2(270.0, 207.0)
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, mob.global_position, "left_hand"),
		"MP2c: server terima sasaran depan kanan (Flashlight kanan + Gun kiri)")
	klien["rot_visual"] = 0.0
	mob.global_position = Vector2(200.0, 270.0)

	# Kes terbalik: Gun kanan + Flashlight kiri.
	mob.hp = 10
	klien["tool_weapon"] = {"right_hand": ID_GUN, "left_hand": ID_FLASHLIGHT}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 207.0, "dy": 200.0, "tangan": "right_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP3: Gun kanan + Flashlight kiri -> server terima gun_shot tangan kanan")
	_tick_sampai_kesan(srv, mob, 10)
	_semak(mob.hp == 9,
		"MP4: peluru Gun kanan beri damage dalam gelap (HP 10 -> %d)" % mob.hp)

	# Dua Gun di luar kawasan gelap: kedua-dua tangan diterima.
	mob.hp = 10
	mob.global_position = Vector2(1000.0, 1070.0)
	klien["pos"] = Vector2(1000.0, 1000.0)
	klien["tool_weapon"] = {"right_hand": ID_GUN, "left_hand": ID_GUN}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 1007.0, "dy": 1000.0, "tangan": "right_hand"})
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 993.0, "dy": 1000.0, "tangan": "left_hand"})
	_semak((srv.get("_drone_peluru") as Array).size() >= 2,
		"MP5: dua Gun -> server terima tembakan kedua-dua tangan")

	# Gun berlampu kanan: server terima tembakan dari Gun itu sendiri.
	mob.hp = 10
	mob.global_position = Vector2(200.0, 270.0)
	klien["pos"] = Vector2(200.0, 200.0)
	klien["tool_weapon"] = {"right_hand": ID_GUN, "left_hand": ""}
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, mob.global_position, "right_hand"),
		"MP6: server_tembakan_boleh terima mob dalam kon lampu Gun kanan")
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 207.0, "dy": 200.0, "tangan": "right_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP7: server terima gun_shot dari Gun berlampu dalam gelap")
	_tick_sampai_kesan(srv, mob, 10)
	_semak(mob.hp == 9,
		"MP8: peluru Gun berlampu beri damage (HP 10 -> %d)" % mob.hp)

	# Mob luar kon lampu Gun ditolak.
	mob.hp = 10
	mob.global_position = Vector2(120.0, 200.0)
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 207.0, "dy": 200.0, "tangan": "right_hand"})
	_semak(not _ada_gun_shot(ws) and (srv.get("_drone_peluru") as Array).is_empty() and mob.hp == 10,
		"MP9: server tolak tembakan Gun berlampu ke mob luar kon")

	# Tanpa lampu: tetap ditolak.
	mob.global_position = Vector2(200.0, 270.0)
	klien["tool_weapon_upgrade"] = {}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 207.0, "dy": 200.0, "tangan": "right_hand"})
	_semak(not _ada_gun_shot(ws) and (srv.get("_drone_peluru") as Array).is_empty(),
		"MP10: server tolak tembakan Gun tanpa lampu dalam gelap")

	# Dua Gun: lampu kanan tidak boleh membenarkan Gun biasa kiri.
	klien["tool_weapon"] = {"right_hand": ID_GUN, "left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(not _ada_gun_shot(ws) and (srv.get("_drone_peluru") as Array).is_empty(),
		"MP11: server tolak Gun biasa kiri guna lampu Gun kanan")
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 207.0, "dy": 200.0, "tangan": "right_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP12: Gun berlampu kanan sendiri masih diterima")

	# Flashlight rosak (durability 0) tidak menyuluh.
	klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {"right_hand": 0, "left_hand": 100}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(not _ada_gun_shot(ws) and (srv.get("_drone_peluru") as Array).is_empty(),
		"MP13: Flashlight durability 0 tidak benarkan tembakan Gun kiri")

	# Laluan equip sebenar server: Flashlight kanan kemudian Gun kiri.
	var inv_srv = srv.get("_inventori_klien")
	if typeof(inv_srv) == TYPE_DICTIONARY:
		(inv_srv as Dictionary)[email] = [
			{"id": ID_FLASHLIGHT, "nama": "Flashlight", "kuantiti": 1, "durability": 100, "uid": "fl-mp"},
			{"id": ID_GUN, "nama": "Basic EVA Blaster", "kuantiti": 1, "durability": 100, "uid": "gun-mp"},
		]
	var rev_awal: int = int((srv.get("_klien")[1] as Dictionary).get("equip_rev", 0))
	srv.call("_equip_aksi", 1, {"id": ID_FLASHLIGHT, "slot": "right_hand", "pakai": true,
		"durability": 100, "uid": "fl-mp"})
	srv.call("_equip_aksi", 1, {"id": ID_GUN, "slot": "left_hand", "pakai": true,
		"durability": 100, "uid": "gun-mp"})
	var klien_eq: Dictionary = srv.get("_klien")[1]
	var tw_eq: Dictionary = klien_eq.get("tool_weapon", {})
	_semak(str(tw_eq.get("right_hand", "")) == ID_FLASHLIGHT
			and str(tw_eq.get("left_hand", "")) == ID_GUN
			and int(klien_eq.get("equip_rev", 0)) >= rev_awal + 2,
		"MP14: server equip Flashlight kanan + Gun kiri dan naikkan equip_rev")
	klien["pos"] = Vector2(200.0, 200.0)
	klien["tool_weapon"] = tw_eq.duplicate()
	klien["tool_weapon_dura"] = (klien_eq.get("tool_weapon_dura", {}) as Dictionary).duplicate()
	klien["tool_weapon_upgrade"] = (klien_eq.get("tool_weapon_upgrade", {}) as Dictionary).duplicate()
	mob.hp = 10
	mob.global_position = Vector2(200.0, 270.0)
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP15: selepas equip sebenar, Gun kiri masih diterima server")

	srv.queue_free()
	dunia.queue_free()
	await _tunggu(40)


func _jalan() -> void:
	await _uji_sp_dua_tangan()
	await _uji_sp_gun_lampu()
	await _uji_server()
	print("HASIL_GUN_FLASHLIGHT_TANGAN=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
