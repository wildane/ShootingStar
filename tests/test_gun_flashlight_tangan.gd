extends Node2D

## Ujian regresi Gelap TheAquaHusk + dua tangan (SP & server MP):
## - Gun berlampu boleh menembak husk dalam suluhan lampunya sendiri.
## - Flashlight di satu tangan + Gun biasa di tangan lain masih menembak.
## - Dua Gun, dan tanpa lampu/luar suluhan tetap ditolak.
## - Harvest/lombong dalam gelap disekat bila tiada lampu; lampu Gun yang
##   menyuluh sasaran juga membenarkannya.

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


func _tambah_penghalang(m: Node2D) -> void:
	# Tiru Penghalang pejal husk sebenar: StaticBody2D layer 16, anak kepada
	# mob. Kon cahaya mesti tidak dipotong oleh collider mob sendiri.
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


func _buat_mob(pos: Vector2, hp: int = 10, dgn_penghalang: bool = false) -> MobUji:
	var m := MobUji.new()
	m.hp = hp
	m.max_hp = hp
	# Mob dalam petak kawasan gelap dianggap mob TheAquaHusk (ID lapisan 1).
	if _kaw != null and is_instance_valid(_kaw) and bool(_kaw.call("dalam_kawasan", pos)):
		m.add_to_group("MobTheAquaHusk")
	add_child(m)
	m.global_position = pos
	if dgn_penghalang:
		_tambah_penghalang(m)
	return m


func _kira_damage_number_root() -> int:
	var n := 0
	for anak in get_children():
		var skrip = anak.get_script()
		if skrip != null and str(skrip.resource_path).ends_with("DamageNumber.gd"):
			n += 1
	return n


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

	# Dua Gun di luar kawasan gelap (ID lapisan 0): kedua-dua pistol boleh menembak.
	_pemain.set("id_lapisan_kawasan", 0)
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
	_pemain.set("id_lapisan_kawasan", 1)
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
	# Harvest/lombong dibenarkan bila lampu Gun menyuluh sasaran.
	_semak(not SuluhanRef.aksi_disekat_gelap(_pemain, mob.global_position),
		"SP14: harvest/lombong dibenarkan bila lampu Gun menyuluh sasaran")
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


## Regresi: sasaran di koridor bawah TheAquaHusk berada di luar rect
## KawasanGelap (bawah 756) tetapi pemain ID 1 masih dalam gelap. Lampu yang
## menyuluh mesti membenarkan tembakan (SP & server MP).
func _uji_sp_koridor_luar_rect() -> void:
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 800.0))
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN})
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(100)
	_kemas_kawasan()
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var mob := _buat_mob(Vector2(200.0, 870.0), 10)
	mob.add_to_group("MobTheAquaHusk")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	_semak(bool(_kaw.call("disuluh_untuk_tembakan", mob.global_position, "right_hand", mob)),
		"SP23: Flashlight + Gun suluh husk koridor bawah luar rect KawasanGelap (ID 1)")
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0, pistol.global_position, [], "right_hand") == mob,
		"SP24: auto-aim dapat husk koridor bawah bila disuluh")
	var ok: bool = false
	if pistol != null:
		ok = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob))
	var kena: bool = await _tunggu_syarat(900, func(): return mob.hp < 10)
	_semak(ok and kena,
		"SP25: tembakan ke husk koridor bawah beri damage (HP 10 -> %d)" % mob.hp)
	var mob_luar := _buat_mob(Vector2(80.0, 800.0), 10)
	mob_luar.add_to_group("MobTheAquaHusk")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	_semak(not bool(_kaw.call("disuluh_untuk_tembakan", mob_luar.global_position, "right_hand", mob_luar)),
		"SP26: sasaran luar kon lampu di koridor bawah tetap ditolak")
	for p in _senarai_peluru():
		p.queue_free()
	mob.queue_free()
	mob_luar.queue_free()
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


func _tick_sampai_kesan(srv, mob, hp_awal: int) -> void:
	for i in 40:
		srv.call("_tick_drone_peluru", 0.02)
		if mob.hp < hp_awal or (srv.get("_drone_peluru") as Array).is_empty():
			break


func _uji_sp_regresi_gelap_penghalang() -> void:
	# Regresi sebenar: husk mempunyai anak Penghalang layer 16; sebelum ini
	# raycast kon memotong kon pada badan husk sendiri dan tembakan gelap gagal.
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var mob := _buat_mob(Vector2(200.0, 270.0), 10, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	_semak(bool(_kaw.call("disuluh_untuk_tembakan", mob.global_position, "left_hand")),
		"SP17: Flashlight + Gun kiri mengesan mob ber-Penghalang dalam kon")
	for anak_lama in get_children():
		var skrip_lama = anak_lama.get_script()
		if skrip_lama != null and str(skrip_lama.resource_path).ends_with("DamageNumber.gd"):
			anak_lama.queue_free()
	await get_tree().process_frame
	var n_dmg_awal := _kira_damage_number_root()
	var ok_tembak: bool = false
	if pistol != null:
		ok_tembak = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob))
	var kena: bool = await _tunggu_syarat(900, func(): return mob.hp < 10)
	_semak(ok_tembak and kena and mob.hp == 9,
		"SP18: SP tembakan gelap pada husk ber-Penghalang kurangkan HP (10 -> %d)" % mob.hp)
	var label_hp := mob.get_node_or_null("DamageHpLabel")
	var ada_bar_hp: bool = label_hp != null and label_hp.get_node_or_null("BarHp") != null
	var ada_angka: bool = _kira_damage_number_root() > n_dmg_awal
	_semak(ada_bar_hp and ada_angka,
		"SP19: SP papar angka damage dan bar HP di klien")
	mob.queue_free()
	await _tunggu(50)

	# Gun berlampu kanan sahaja, sasaran ber-Penghalang: kon dari muncung pistol.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN},
		{"right_hand": _data_gun_lampu()})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	pistol = _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var mob2 := _buat_mob(Vector2(200.0, 270.0), 10, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var ok_lampu: bool = false
	if pistol != null:
		ok_lampu = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob2))
	var kena2: bool = await _tunggu_syarat(900, func(): return mob2.hp < 10)
	_semak(ok_lampu and kena2 and mob2.hp == 9,
		"SP20: SP lampu Gun sendiri pada husk ber-Penghalang kurangkan HP (10 -> %d)" % mob2.hp)
	mob2.queue_free()
	await _tunggu(50)

	# Flashlight kanan + Gun berlampu kiri: sasaran dalam kon lampu Gun kiri
	# (di luar kon Flashlight kanan) masih sah; tanpa lampu ia ditolak.
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN},
		{"left_hand": _data_gun_lampu()})
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(80)
	_kemas_kawasan()
	pistol = _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var mob3 := _buat_mob(Vector2(255.0, 320.0), 10, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var tangan_kiri_ok: bool = bool(_kaw.call("disuluh_untuk_tembakan", mob3.global_position, "left_hand"))
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN},
		{"left_hand": {"id": ID_GUN, "nama": "Basic EVA Blaster", "ikon_path": IKON_GUN,
			"scene_path": SCENE_GUN, "kuantiti": 1, "durability": 100}})
	await _tunggu(60)
	_kemas_kawasan()
	var tangan_kiri_tanpa_lampu: bool = bool(_kaw.call("disuluh_untuk_tembakan", mob3.global_position, "left_hand"))
	_semak(tangan_kiri_ok and not tangan_kiri_tanpa_lampu,
		"SP21: kon lampu Gun kiri dari muncung pistol meliputi sasaran di luar kon Flashlight kanan")
	mob3.queue_free()
	await _tunggu(50)

	# Klien MP: pistol guna posisi muncung sebenar (bukan posisi node pistol)
	# dan laluan MP tidak cipta peluru lokal.
	NetworkManager.aktif = true
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	var mob4 := _buat_mob(Vector2(200.0, 270.0), 10, true)
	mob4.set_meta("id_net", 42)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var muncung4: Vector2 = Vector2.ZERO
	var pos_nod4: Vector2 = Vector2.ZERO
	var tangan_pistol: String = ""
	if pistol != null:
		var mv = pistol.call("posisi_muncung")
		if mv is Vector2:
			muncung4 = mv as Vector2
		pos_nod4 = pistol.global_position
		tangan_pistol = str(pistol.get("_tangan_tetap"))
	var n_peluru_awal := _bil_peluru()
	var dikirim: bool = false
	if pistol != null:
		dikirim = bool(pistol.call("_tembak_pistol", _pemain, pistol, mob4))
	_semak(dikirim and tangan_pistol == "left_hand"
			and muncung4.distance_to(pos_nod4) > 0.1
			and _bil_peluru() == n_peluru_awal,
		"SP22: klien MP tembak tangan kiri guna muncung pistol sebenar tanpa peluru lokal")
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	mob4.queue_free()
	_kaw.queue_free()
	_pemain.queue_free()
	await _tunggu(60)


## Regresi sebenar: pemain dalam state angkasa memakai visual cut-out yang
## menyorok SpriteAngkasa/SpriteBase. Klien mesti hantar rotation SpriteAngkasa
## (bukan SpriteBase basi) supaya kon server tidak menghala arah salah dan
## menolak gun_shot (tiada peluru/HP turun walaupun bunyi, kunci dan reload).
func _uji_mp_angkasa_cutout() -> void:
	var email := "gun.angkasa@shootingstar.test"
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	var dunia := Node2D.new()
	dunia.name = "DuniaAngkasaUji"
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
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	var sm = _pemain.get_node_or_null("StateMachine")
	var state_angkasa = sm.get_node_or_null("AngkasaState") if sm != null else null
	var spr_base := _pemain.get_node_or_null("SpriteBase") as Sprite2D
	var spr_ang := _pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	var angkasa_sedia: bool = sm != null and state_angkasa != null \
			and spr_base != null and spr_ang != null
	if angkasa_sedia:
		spr_base.rotation = 0.0
		sm.call("tukar_state", state_angkasa)
		# Menghadap bawah dalam angkasa: UP.rotated(PI) = DOWN.
		spr_ang.rotation = PI
		# Tiru visual cut-out lalai: kedua-dua sprite sumber tersorok.
		spr_ang.visible = false
		spr_base.visible = false
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	await _tunggu(80)
	_kemas_kawasan()
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)
	var mob := MobUji.new()
	mob.hp = 10
	mob.max_hp = 10
	mob.set_meta("id_net", 11)
	dunia.add_child(mob)
	mob.global_position = Vector2(200.0, 270.0)
	_tambah_penghalang(mob)
	await _tunggu(60)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_kemas_kawasan()
	var mw = load("res://scene/level_3/MultiplayerWorld.gd").new()
	var rot_kirim: float = float(mw.call("_rotasi_visual", _pemain))
	mw.free()
	var arah_klien: Vector2 = GunAutoFireRef.arah_hadap(_pemain)
	var klien_boleh: bool = angkasa_sedia \
			and bool(_kaw.call("disuluh_untuk_tembakan", mob.global_position, "left_hand"))
	var muncung: Vector2 = Vector2(200.0, 200.0)
	if pistol != null:
		var pm = pistol.call("posisi_muncung")
		if pm is Vector2:
			muncung = pm as Vector2
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot"] = 0.0
	klien["state"] = "angkasa"
	klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
	klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
	klien["tool_weapon_upgrade"] = {}
	_bersih_gun(klien)
	# Nilai lama yang salah (SpriteBase basi = 0) menghala atas: ditolak.
	klien["rot_visual"] = spr_base.rotation if spr_base != null else 0.0
	var basi_ditolak: bool = not SuluhanRef.server_tembakan_boleh(srv, 1,
			mob.global_position, "left_hand", muncung)
	klien["rot_visual"] = rot_kirim
	var betul_diterima: bool = SuluhanRef.server_tembakan_boleh(srv, 1,
			mob.global_position, "left_hand", muncung)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 11, "dx": muncung.x, "dy": muncung.y,
		"tangan": "left_hand"})
	var ditembak: bool = _ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty()
	_tick_sampai_kesan(srv, mob, 10)
	_semak(angkasa_sedia and absf(angle_difference(rot_kirim, PI)) < 0.001
			and arah_klien.dot(Vector2.DOWN) > 0.99 and klien_boleh,
		"MP19: klien angkasa + cutout hantar rot_visual SpriteAngkasa, bukan SpriteBase basi; kunci sasaran berjaya")
	_semak(basi_ditolak and betul_diterima and ditembak and mob.hp == 9,
		"MP20: server terima gun_shot angkasa dengan rot_visual betul -> peluru + HP 10 -> %d" % mob.hp)
	srv.queue_free()
	dunia.queue_free()
	_pemain.queue_free()
	await _tunggu(40)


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
	_tambah_penghalang(mob)
	await _tunggu(40)

	# Flashlight kanan + Gun kiri: gun_shot tangan kiri mesti diterima.
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(_ada_gun_shot(ws) and not (srv.get("_drone_peluru") as Array).is_empty(),
		"MP1: Flashlight kanan + Gun kiri -> server terima gun_shot tangan kiri (mob ber-Penghalang)")
	# Putar pemain menjauhi sasaran semasa peluru terbang: tembakan yang sah
	# pada masa tembakan tetap mesti memberi damage (tiada semakan semula kon).
	klien["rot_visual"] = PI
	_tick_sampai_kesan(srv, mob, 10)
	klien["rot_visual"] = 0.0
	var mp2_ok: bool = mob.hp == 9
	var ada_hit_hp: bool = false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "gun_hit" \
				and int(m.get("hp", -1)) == 9 and int(m.get("max_hp", 0)) == 10:
			ada_hit_hp = true
	_semak(mp2_ok and ada_hit_hp,
		"MP2: peluru Gun kiri beri damage pada husk ber-Penghalang walaupun pemain berpusing (HP 10 -> %d), gun_hit bawa hp/max_hp" % mob.hp)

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

	# Flashlight kanan + Gun berlampu kiri: kon lampu Gun kiri sendiri (dari
	# muncung pistol) sah walaupun sasaran di luar kon Flashlight kanan.
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot"] = 0.0
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"left_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(255.0, 320.0), "left_hand")
			and not SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(255.0, 320.0), "right_hand"),
		"MP12b: server guna kon lampu Gun kiri dari muncung pistol untuk tembakan kiri")
	klien["tool_weapon_upgrade"] = {}
	_semak(not SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(255.0, 320.0), "left_hand"),
		"MP12c: tanpa lampu, sasaran di luar kon Flashlight kanan ditolak")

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
	mob.queue_free()
	await _tunggu(50)

	# Mob neutral tidak ditembak auto (peraturan sedia ada) walaupun dalam
	# suluhan; selepas bertukar aggressive server terima tembakan.
	var mob_neutral := MobUji.new()
	mob_neutral.hp = 10
	mob_neutral.max_hp = 10
	mob_neutral.jenis = JenisMob.Jenis.NEUTRAL
	mob_neutral.set_meta("id_net", 3)
	dunia.add_child(mob_neutral)
	mob_neutral.global_position = Vector2(200.0, 270.0)
	_tambah_penghalang(mob_neutral)
	await _tunggu(40)
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot"] = 0.0
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 3, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	_semak(not _ada_gun_shot(ws) and mob_neutral.hp == 10,
		"MP16: mob neutral dalam gelap tidak ditembak auto")
	mob_neutral.jenis = JenisMob.Jenis.AGGRESSIVE
	_bersih_gun(klien)
	ws.mesej.clear()
	srv.set("_drone_peluru", [])
	await _tunggu(20)
	srv.call("_gun_shot", 1, {"id_musuh": 3, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
	var neutral_jadi_agresif: bool = _ada_gun_shot(ws)
	if neutral_jadi_agresif:
		_tick_sampai_kesan(srv, mob_neutral, 10)
	_semak(neutral_jadi_agresif and mob_neutral.hp == 9,
		"MP17: mob neutral yang jadi aggressive boleh ditembak dalam suluhan (HP 10 -> %d)" % mob_neutral.hp)
	mob_neutral.queue_free()
	await _tunggu(30)

	# Husk sebenar (ada Penghalang layer 16): tembakan gelap kurangkan HP,
	# mati bila HP habis, dan server siar musuh_mati + gun_hit hp 0.
	var husk = load("res://scene/Mob/HuskLurker/HuskLurker.tscn").instantiate()
	if husk != null:
		husk.set_meta("id_net", 9)
		husk.add_to_group("MobTheAquaHusk")
		dunia.add_child(husk)
		husk.set_process(false)
		husk.set_physics_process(false)
		husk.global_position = Vector2(200.0, 270.0)
		husk.set("hp", 1)
		husk.set("max_hp", 1)
		await _tunggu(60)
		klien["pos"] = Vector2(200.0, 200.0)
		klien["rot"] = 0.0
		klien["rot_visual"] = 0.0
		klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
		klien["tool_weapon_upgrade"] = {}
		klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
		_bersih_gun(klien)
		ws.mesej.clear()
		srv.set("_drone_peluru", [])
		await _tunggu(20)
		srv.call("_gun_shot", 1, {"id_musuh": 9, "dx": 193.0, "dy": 200.0, "tangan": "left_hand"})
		var ditembak: bool = _ada_gun_shot(ws)
		if ditembak:
			_tick_sampai_kesan(srv, husk, 1)
		srv.call("_kemas_kini_musuh_mati")
		var ada_mati: bool = false
		var ada_hit_0: bool = false
		for m in ws.mesej:
			if typeof(m) != TYPE_DICTIONARY:
				continue
			if str(m.get("kesan", "")) == "musuh_mati" and int(m.get("id", 0)) == 9:
				ada_mati = true
			if str(m.get("kesan", "")) == "gun_hit" and int(m.get("hp", -1)) == 0:
				ada_hit_0 = true
		_semak(ditembak and bool(husk.get("sedang_mati")) and ada_mati and ada_hit_0,
			"MP18: Husk sebenar dalam gelap mati bila HP habis; siar gun_hit HP 0 + musuh_mati")
		husk.queue_free()
		await _tunggu(30)

	# Sasaran koridor bawah di luar rect KawasanGelap: klien ID 1 dengan
	# lampu yang menyuluh mesti dibenarkan.
	klien["id_lapisan_kawasan"] = 1
	klien["pos"] = Vector2(200.0, 800.0)
	klien["rot"] = 0.0
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN}
	klien["tool_weapon_dura"] = {"right_hand": 100, "left_hand": 100}
	klien["tool_weapon_upgrade"] = {}
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(200.0, 870.0), "left_hand"),
		"MP21: server benarkan tembakan ke sasaran koridor bawah dalam kon lampu (ID 1)")
	_semak(not SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(80.0, 800.0), "left_hand"),
		"MP22: server tolak sasaran luar kon lampu di koridor bawah")
	srv.queue_free()
	dunia.queue_free()
	await _tunggu(40)


func _jalan() -> void:
	await _uji_sp_dua_tangan()
	await _uji_sp_gun_lampu()
	await _uji_sp_regresi_gelap_penghalang()
	await _uji_sp_koridor_luar_rect()
	await _uji_mp_angkasa_cutout()
	await _uji_server()
	print("HASIL_GUN_FLASHLIGHT_TANGAN=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
