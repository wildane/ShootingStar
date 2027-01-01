extends Node2D

## Ujian headless peraturan kawasan gelap TheAquaHusk:
## - Tembak mob hanya kena bila mob dalam suluhan Flashlight.
## - Harvest/scrap/lombong disekat bila benar-benar gelap (tiada lampu atau
##   sasaran di luar suluhan), tetapi dibenarkan bila disuluh Flashlight atau
##   lampu Gun (mana-mana tangan, walaupun tangan lagi satu pegang Pickaxe/Drill;
##   tiada syarat tangan kosong untuk aksi umum). Broken Wall Console pula
##   disuluh Flashlight/lampu Gun atau bulatan cahaya 35.2 px keliling pemain.
## - Ambil item/beg dan panel BegBarang/Storage masih boleh dibuka.
## - SP dan server MP guna logik sama (server tolak + status_popup).
## - Pemain di luar kawasan gelap kekal boleh menembak/melombong seperti biasa.

const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const DRONE_BULLET := preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const SARANG_SCRIPT := preload("res://scene/biome_lebah/SarangLebah.gd")
const METEOR := preload("res://scene/meteorite/meteoritecluster.tscn")
const BATU_SCRIPT := preload("res://scene/biome_lebah/BatuLombongBiome.gd")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const ID_GUN := "item_0043"
const ID_PICKAXE := "item_0044"
const ID_DRILL := "item_0045"
const ID_FLASHLIGHT := "item_0047"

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

class MeteorPalsu extends Node2D:
	var hp: int = 10
	func take_damage(_jatuhkan: bool = true) -> void:
		hp -= 2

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


func _ada_popup_gelap() -> bool:
	var akar := get_tree().current_scene
	if akar == null:
		akar = self
	for n in akar.find_children("*", "Label", true, false):
		if n is Label and str((n as Label).text).to_lower().contains("dark"):
			return true
	return false


func _ada_popup_dalam_mesej(ws: WsPalsu, kata: String) -> bool:
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains(kata):
			return true
	return false


func _buat_kawasan() -> Node2D:
	var kaw := KAWASAN_SCRIPT.new() as Node2D
	add_child(kaw)
	kaw.set_process(false)
	return kaw


func _buat_pemain(pos: Vector2) -> Node2D:
	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	add_child(p)
	# Pemain dalam TheAquaHusk guna ID lapisan 1 (gelap ikut ID lapisan).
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


func _kemas_kawasan() -> void:
	if _kaw != null:
		_kaw.call("_kemas_kini", 0.05)


func _data_gun_lampu() -> Dictionary:
	return {"id": ID_GUN, "durability": 100, "lamp": true, "uid": "gun-lampu-aqua"}


func _buat_mob(pos: Vector2, hp: int = 10) -> MobUji:
	var m := MobUji.new()
	m.hp = hp
	m.max_hp = hp
	# Mob dalam petak kawasan gelap dianggap mob TheAquaHusk (ID lapisan 1).
	if _kaw != null and bool(_kaw.call("dalam_kawasan", pos)):
		m.add_to_group("MobTheAquaHusk")
	add_child(m)
	m.global_position = pos
	return m


func _macam_dalam_gelap() -> bool:
	return _kaw.call("dalam_kawasan", _pemain.global_position)


func _uji_sp() -> void:
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_FLASHLIGHT})
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(60)
	_kemas_kawasan()
	await _tunggu(30)
	_semak(_macam_dalam_gelap(), "SP0: pemain berada dalam kawasan gelap")
	_semak(bool(_kaw.get("lampu_menyala")) and bool(_kaw.call("disuluh_flashlight", Vector2(200.0, 280.0))),
		"SP1: Flashlight menyala dan sasaran bawah dalam suluhan")
	_semak(not bool(_kaw.call("disuluh_flashlight", Vector2(120.0, 200.0))),
		"SP1b: sasaran sisi kiri di luar suluhan")

	# Tembakan: mob luar suluhan tiada sasaran; dalam suluhan boleh dikunci.
	var mob_luar := _buat_mob(Vector2(120.0, 200.0), 10)
	var mob_dalam := _buat_mob(Vector2(200.0, 120.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0) == null,
		"SP2: auto-aim tiada sasaran bila mob luar suluhan")
	_semak(GunAutoFireRef.tembak_sp(_pemain, mob_luar) == null,
		"SP3: tembakan SP ke mob luar suluhan miss (tiada peluru)")
	mob_dalam.global_position = Vector2(200.0, 282.0)
	# daripada mob luar ke dalam suluhan: auto-aim pilih mob dalam.
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0) == mob_dalam,
		"SP4: auto-aim pilih mob dalam suluhan")
	var peluru_sah := GunAutoFireRef.tembak_sp(_pemain, mob_dalam)
	_semak(peluru_sah != null, "SP5: tembakan SP ke mob dalam suluhan berjaya")
	if peluru_sah != null:
		peluru_sah.queue_free()
	# Peluru luar suluhan masih tidak merosakkan walaupun collide.
	var peluru_miss := DRONE_BULLET.instantiate() as Area2D
	add_child(peluru_miss)
	peluru_miss.set("damage", 1.0)
	peluru_miss.set_meta("pemain_penembak", _pemain)
	peluru_miss.global_position = Vector2(120.0, 200.0)
	peluru_miss.call("_on_body_entered", mob_luar)
	_semak(mob_luar.hp == 10, "SP6: peluru ke mob luar suluhan tidak kurangkan HP")
	var peluru_kena := DRONE_BULLET.instantiate() as Area2D
	add_child(peluru_kena)
	peluru_kena.set("damage", 1.0)
	peluru_kena.set_meta("pemain_penembak", _pemain)
	peluru_kena.call("_on_body_entered", mob_dalam)
	_semak(mob_dalam.hp == 9, "SP7: peluru ke mob dalam suluhan kurangkan HP (10->9)")
	mob_luar.queue_free()
	mob_dalam.queue_free()
	await _tunggu(30)

	# Pistol auto juga tolak sasaran luar suluhan.
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(pistol != null, "SP8: nod Pistol wujud")
	if pistol != null:
		var mob_pistol := _buat_mob(Vector2(120.0, 200.0), 10)
		await get_tree().physics_frame
		_semak(not bool(pistol.call("_tembak_pistol", _pemain, pistol, mob_pistol)),
			"SP8b: _tembak_pistol tolak sasaran luar suluhan")
		mob_pistol.queue_free()

	# Broken Wall Console: disuluh Flashlight + satu tangan kosong boleh harvest.
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ""})
	await _tunggu(30)
	_kemas_kawasan()
	var konsol := KONSOL.instantiate() as Node2D
	add_child(konsol)
	konsol.global_position = Vector2(200.0, 218.0)
	konsol.set_process(false)
	await _tunggu(30)
	_kemas_kawasan()
	_semak(bool(_kaw.call("disuluh_untuk_tembakan", konsol.global_position, "")),
		"SP9: konsol memang berada dalam suluhan")
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_k := int(konsol.get("baki_ketukan"))
	var konsol_disuluh_ok: bool = bool(konsol.call("harvest", _pemain))
	_semak(konsol_disuluh_ok and int(konsol.get("baki_ketukan")) == baki_k - 1,
		"SP10: harvest konsol dalam gelap dibenarkan bila disuluh Flashlight + satu tangan kosong (baki kekal -1)")
	await _tunggu(20)
	_semak(not _ada_popup_gelap() and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP11: tiada popup tolak gelap untuk konsol yang disuluh")
	# Konsol di luar suluhan Flashlight: tetap disekat + popup.
	konsol.global_position = Vector2(120.0, 200.0)
	await _tunggu(20)
	_kemas_kawasan()
	_semak(not bool(_kaw.call("disuluh_flashlight", konsol.global_position)),
		"SP11b: konsol di luar suluhan memang tidak disuluh")
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_luar := int(konsol.get("baki_ketukan"))
	_semak(not bool(konsol.call("harvest", _pemain)) and int(konsol.get("baki_ketukan")) == baki_luar,
		"SP11c: harvest konsol dalam gelap tanpa suluhan disekat (baki kekal)")
	await _tunggu(20)
	_semak(not _ada_popup_gelap() and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP11d: konsol 80 px di luar jidar sentuh tidak buat popup (sekatan kekal)")
	konsol.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(30)

	# Broken Wall Console disuluh lampu Gun (mana-mana tangan) + satu tangan kosong.
	var konsol_gun := KONSOL.instantiate() as Node2D
	add_child(konsol_gun)
	konsol_gun.global_position = Vector2(200.0, 218.0)
	konsol_gun.set_process(false)
	var spr_sp := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr_sp != null:
		spr_sp.rotation = 0.0
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN}, {"right_hand": _data_gun_lampu()})
	await _tunggu(60)
	_kemas_kawasan()
	_semak(bool(_kaw.get("lampu_menyala")) and str(_kaw.get("_sumber_jenis")) == "gun" \
			and str(_kaw.get("_tangan_lampu_gun")) == "right_hand" \
			and bool(_kaw.call("disuluh_untuk_tembakan", konsol_gun.global_position, "right_hand")),
		"SP11e: lampu Gun kanan menyuluh konsol dalam gelap")
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_gun_kanan := int(konsol_gun.get("baki_ketukan"))
	_semak(bool(konsol_gun.call("harvest", _pemain)) \
			and int(konsol_gun.get("baki_ketukan")) == baki_gun_kanan - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP11f: harvest konsol dengan Gun berlampu kanan + tangan kiri kosong dibenarkan")
	await _tunggu(20)
	# Tangan kiri pegang Gun berlampu, tangan kanan kosong.
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_GUN}, {"left_hand": _data_gun_lampu()})
	await _tunggu(60)
	_kemas_kawasan()
	_semak(bool(_kaw.get("lampu_menyala")) and str(_kaw.get("_tangan_lampu_gun")) == "left_hand" \
			and bool(_kaw.call("disuluh_untuk_tembakan", konsol_gun.global_position, "left_hand")),
		"SP11g: lampu Gun kiri menyuluh konsol dalam gelap")
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_gun_kiri := int(konsol_gun.get("baki_ketukan"))
	_semak(bool(konsol_gun.call("harvest", _pemain)) \
			and int(konsol_gun.get("baki_ketukan")) == baki_gun_kiri - 1,
		"SP11h: harvest konsol dengan Gun berlampu kiri + tangan kanan kosong dibenarkan")
	await _tunggu(20)
	# Gun tanpa lampu: tetap disekat + popup.
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_GUN},
		{"left_hand": {"id": ID_GUN, "durability": 100}})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_gun_tanpa := int(konsol_gun.get("baki_ketukan"))
	_semak(not bool(konsol_gun.call("harvest", _pemain)) \
			and int(konsol_gun.get("baki_ketukan")) == baki_gun_tanpa \
			and _pemain.has_meta("suluhan_tolak_masa"),
		"SP11i: Gun tanpa lampu tidak menyuluh konsol -> harvest disekat + popup merah gelap")
	konsol_gun.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(30)

	# Harvest mayat: tanpa lampu disekat + popup.
	EquipRef.set_slot_items(_pemain, {"left_hand": "", "right_hand": ID_PICKAXE})
	await _tunggu(30)
	_kemas_kawasan()
	var mayat := MAYAT_HUSK.instantiate() as Node2D
	mayat.set("had_harvest", 0)
	mayat.set("jumlah_harvest", 5)
	mayat.set("masa_muncul", 0.0)
	add_child(mayat)
	mayat.global_position = Vector2(200.0, 240.0)
	mayat.set_process(false)
	mayat.set("_pemain_harvest", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_m := int(mayat.call("baki_harvest"))
	mayat.call("harvest")
	_semak(int(mayat.call("baki_harvest")) == baki_m \
			and _pemain.has_meta("suluhan_tolak_masa") and _ada_popup_gelap(),
		"SP12: harvest mayat tanpa lampu disekat + popup merah gelap")

	# Flashlight + Pickaxe (dua tangan penuh, tiada tangan kosong): dibenarkan.
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_fl := int(mayat.call("baki_harvest"))
	mayat.call("harvest")
	_semak(int(mayat.call("baki_harvest")) == baki_fl - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP12b: harvest mayat dengan Flashlight + Pickaxe dibenarkan (baki -1, tiada popup)")

	# Lampu Gun kanan + Pickaxe kiri (lampu di tangan lain, dua tangan penuh).
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_PICKAXE, "right_hand": ID_GUN},
		{"right_hand": _data_gun_lampu()})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_gl := int(mayat.call("baki_harvest"))
	mayat.call("harvest")
	_semak(bool(_kaw.get("lampu_menyala")) and str(_kaw.get("_sumber_jenis")) == "gun" \
			and int(mayat.call("baki_harvest")) == baki_gl - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP12c: harvest mayat dengan lampu Gun kanan + Pickaxe kiri dibenarkan (baki -1)")
	mayat.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(20)

	# Harvest sarang lebah: tanpa lampu disekat; disuluh Flashlight dibenarkan.
	EquipRef.set_slot_items(_pemain, {"left_hand": "", "right_hand": ID_PICKAXE})
	await _tunggu(30)
	_kemas_kawasan()
	var sarang := SARANG_SCRIPT.new() as Node2D
	add_child(sarang)
	sarang.global_position = Vector2(200.0, 240.0)
	sarang.set_process(false)
	sarang.set_deferred("monitoring", false)
	sarang.set("_pemain_harvest", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var madu_awal := int(sarang.get("madu"))
	sarang.call("harvest")
	_semak(int(sarang.get("madu")) == madu_awal and _pemain.has_meta("suluhan_tolak_masa"),
		"SP13: harvest sarang lebah tanpa lampu disekat + popup")
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var madu_fl := int(sarang.get("madu"))
	sarang.call("harvest")
	_semak(int(sarang.get("madu")) == madu_fl - 1 and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP13b: harvest sarang lebah dengan Flashlight + Pickaxe dibenarkan (madu -1)")
	sarang.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(20)

	# Drill meteorit: tanpa lampu disekat; disuluh Flashlight/lampu Gun dibenarkan.
	EquipRef.set_slot_items(_pemain, {"left_hand": "", "right_hand": ID_DRILL})
	await _tunggu(30)
	_kemas_kawasan()
	var meteor := METEOR.instantiate() as Node2D
	add_child(meteor)
	meteor.global_position = Vector2(200.0, 260.0)
	meteor.set_physics_process(false)
	meteor.set("_pemain_sentuh", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_m_awal := int(meteor.get("hp"))
	meteor.call("take_damage")
	_semak(int(meteor.get("hp")) == hp_m_awal and _pemain.has_meta("suluhan_tolak_masa"),
		"SP14: drill meteorit tanpa lampu disekat + popup")
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_DRILL})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_m_sebelum := int(meteor.get("hp"))
	meteor.call("take_damage")
	_semak(int(meteor.get("hp")) < hp_m_sebelum and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP14b: drill meteorit dengan Flashlight + Drill dibenarkan (HP turun)")
	# Disuluh tetapi sasaran di luar kon: masih gelap -> disekat + popup.
	meteor.global_position = Vector2(120.0, 200.0)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_m_luar := int(meteor.get("hp"))
	meteor.call("take_damage")
	_semak(int(meteor.get("hp")) == hp_m_luar and _pemain.has_meta("suluhan_tolak_masa"),
		"SP14c: sasaran di luar suluhan masih disekat + popup")
	meteor.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(20)

	# Gali batu: tanpa lampu disekat; lampu Gun + Drill (dua tangan penuh) dibenarkan.
	EquipRef.set_slot_items(_pemain, {"left_hand": "", "right_hand": ID_DRILL})
	await _tunggu(30)
	_kemas_kawasan()
	var batu := BATU_SCRIPT.new() as Node2D
	add_child(batu)
	batu.global_position = Vector2(200.0, 260.0)
	batu.set("_pemain_sentuh", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_b_awal := int(batu.get("hp"))
	batu.call("take_damage")
	_semak(int(batu.get("hp")) == hp_b_awal and _pemain.has_meta("suluhan_tolak_masa"),
		"SP15: gali batu tanpa lampu disekat + popup")
	EquipRef.set_slot_items(_pemain, {"left_hand": ID_DRILL, "right_hand": ID_GUN},
		{"right_hand": _data_gun_lampu()})
	await _tunggu(60)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_b_sebelum := int(batu.get("hp"))
	batu.call("take_damage")
	_semak(bool(_kaw.get("lampu_menyala")) and str(_kaw.get("_sumber_jenis")) == "gun" \
			and int(batu.get("hp")) == hp_b_sebelum - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"SP15b: gali batu dengan lampu Gun kanan + Drill kiri dibenarkan (HP -1)")
	batu.queue_free()
	_pemain.remove_meta("suluhan_tolak_masa")
	await _tunggu(20)

	# Masih boleh: beg/drop dan panel BegBarang dalam gelap.
	_pemain.global_position = Vector2(200.0, 220.0)
	await _tunggu(20)
	var item := {
		"id": "item_0009", "nama": "Steel",
		"ikon": load("res://scene/Item/0009Steel/Image_steel.png"),
		"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
		"scene_path": "res://scene/Item/0009Steel/Steel.tscn", "kuantiti": 2,
	}
	var beg = BEG_SCRIPT.spawn(self, Vector2(200.0, 205.0), [item])
	await _tunggu(60)
	var butang: Button = beg.get("_butang") if beg != null else null
	_semak(beg != null and butang != null and butang.visible,
		"SP16: beg/drop masih boleh didekati dalam gelap")
	if beg != null:
		beg.call("_togol_panel")
		var panel = beg.get("_panel")
		_semak(panel != null and panel.visible,
			"SP17: panel BegBarang masih boleh dibuka dalam gelap")
		beg.queue_free()
	await _tunggu(30)

	# Pemain di luar kawasan gelap (ID lapisan 0): peraturan lama kekal.
	_pemain.set("id_lapisan_kawasan", 0)
	_pemain.global_position = Vector2(1000.0, 1000.0)
	_kemas_kawasan()
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_FLASHLIGHT})
	await _tunggu(30)
	var mob_luar_kawasan := _buat_mob(Vector2(1000.0, 1090.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0) == mob_luar_kawasan,
		"SP18: luar kawasan gelap tiada sekatan suluhan")
	mob_luar_kawasan.queue_free()
	await _tunggu(20)
	_semak(not SuluhanRef.aksi_disekat_gelap(_pemain, Vector2(1000.0, 1030.0)),
		"SP19: harvest/lombong luar kawasan gelap tidak disekat")


func _uji_server() -> void:
	var email := "aqua.gelap@shootingstar.test"
	var dunia := Node2D.new()
	dunia.name = "DuniaUji"
	add_child(dunia)
	# Guna kawasan yang sama; server cari melalui group KegelapanAquaHusk.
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
		"tool_weapon": {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN},
		"tool_weapon_dura": {}, "tool_weapon_uid": {}, "equip_rev": 0,
		"konsol_id": 0, "konsol_masa": 0.0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	var mob := MobUji.new()
	mob.name = "MobServerUji"
	mob.hp = 10
	mob.max_hp = 10
	mob.set_meta("id_net", 1)
	dunia.add_child(mob)
	mob.global_position = Vector2(200.0, 280.0)
	await _tunggu(40)

	# Server terima tembakan hanya bila mob dalam suluhan Flashlight.
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 200.0, "dy": 230.0, "tangan": "right_hand"})
	var ada_shot := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "gun_shot":
			ada_shot = true
	_semak(ada_shot, "MP1: server terima gun_shot ke mob dalam suluhan")
	# Mob di luar suluhan: ditolak.
	mob.global_position = Vector2(120.0, 200.0)
	srv.set("_drone_peluru", [])
	if klien.has("gun_tangan"):
		(klien["gun_tangan"] as Dictionary).clear()
	klien.erase("gun_reload_sampai")
	ws.mesej.clear()
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 200.0, "dy": 230.0, "tangan": "right_hand"})
	_semak((srv.get("_drone_peluru") as Array).is_empty() and ws.mesej.is_empty(),
		"MP2: server tolak gun_shot ke mob luar suluhan")
	# Tanpa Flashlight dalam gelap: ditolak.
	mob.global_position = Vector2(200.0, 280.0)
	klien["tool_weapon"] = {"left_hand": "", "right_hand": ID_GUN}
	klien.erase("gun_tangan")
	klien.erase("gun_reload_sampai")
	ws.mesej.clear()
	srv.call("_gun_shot", 1, {"id_musuh": 1, "dx": 200.0, "dy": 230.0, "tangan": "right_hand"})
	_semak((srv.get("_drone_peluru") as Array).is_empty() and ws.mesej.is_empty(),
		"MP3: server tolak tembakan dalam gelap tanpa Flashlight")
	_semak(not SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(200.0, 280.0)),
		"MP4: server_tembakan_boleh ikut state klien (tiada suluhan)")
	# Flashlight rosak/durability 0: ditolak.
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN}
	klien["tool_weapon_dura"] = {"left_hand": 0}
	_semak(not SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(200.0, 280.0)),
		"MP5: server tolak suluhan bila durability Flashlight 0")
	klien["tool_weapon_dura"] = {}

	# Harvest konsol server: disuluh Flashlight + satu tangan kosong diterima.
	var konsol := KONSOL.instantiate() as Node2D
	konsol.name = "KonsolServerUji"
	dunia.add_child(konsol)
	konsol.global_position = Vector2(200.0, 218.0)
	await _tunggu(20)
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot"] = 0.0
	klien["rot_visual"] = 0.0
	klien["state"] = "base"
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	klien["tool_weapon_dura"] = {}
	klien["konsol_id"] = 0
	klien["konsol_masa"] = 0.0
	ws.mesej.clear()
	var baki_k := int(konsol.get("baki_ketukan"))
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, konsol.global_position),
		"MP6a: server_tembakan_boleh suluh konsol dengan Flashlight (tangan kosong)")
	_semak(not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"MP6b: server_konsol_disekat_gelap benarkan konsol disuluh Flashlight")
	srv.call("_lombong_konsol", 1, 1)
	var popup_k := false
	var drop_k := false
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_k = true
		if str(m.get("type", "")) == "drop":
			drop_k = true
	_semak(int(konsol.get("baki_ketukan")) == baki_k - 1 and drop_k and not popup_k,
		"MP6c: server benarkan harvest konsol disuluh dalam gelap (baki kekal -1, tiada popup)")
	# Konsol tidak disuluh (pemain hadap atas, 48 px dari konsol di luar bulatan
	# 35.2 px): ditolak tanpa popup merah gelap.
	klien["rot_visual"] = PI
	klien["pos"] = Vector2(200.0, 170.0)
	klien["konsol_masa"] = 0.0
	ws.mesej.clear()
	_semak(SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"MP6d: server_konsol_disekat_gelap tolak konsol di luar kon dan bulatan")
	var baki_unlit := int(konsol.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 1)
	var popup_u := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_u = true
	_semak(int(konsol.get("baki_ketukan")) == baki_unlit and popup_u,
		"MP6e: server tolak harvest konsol di luar kon (dan di luar bulatan) + popup merah gelap")
	# Kembalikan jarak dekat (masih > jejari bulatan 35.2 px) untuk ujian lampu Gun.
	klien["pos"] = Vector2(200.0, 200.0)
	# Peraturan umum harvest/scrap/lombong: disuluh Flashlight atau lampu Gun
	# (mana-mana tangan, termasuk bila tangan lagi satu pegang Pickaxe/Drill)
	# dibenarkan; hanya benar-benar gelap disekat + popup.
	klien["rot_visual"] = 0.0
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, konsol.global_position),
		"MP7: server_aksi_disekat benarkan harvest disuluh Flashlight")
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, Vector2(200.0, 280.0)),
		"MP7g: Flashlight + Pickaxe (dua tangan penuh) tetap disuluh")
	klien["tool_weapon"] = {"left_hand": ID_PICKAXE, "right_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100}
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, Vector2(200.0, 280.0)),
		"MP7h: lampu Gun kanan + Pickaxe kiri (dua tangan penuh) disuluh")
	klien["tool_weapon"] = {"left_hand": ID_GUN, "right_hand": ID_DRILL}
	klien["tool_weapon_upgrade"] = {"left_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"left_hand": 100}
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, Vector2(200.0, 280.0)),
		"MP7h2: lampu Gun kiri + Drill kanan (dua tangan penuh) disuluh")
	klien["tool_weapon"] = {"left_hand": "", "right_hand": ID_PICKAXE}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	_semak(SuluhanRef.server_aksi_disekat(srv, klien, Vector2(200.0, 280.0)),
		"MP7i: tanpa lampu harvest masih disekat")

	# Konsol disuluh lampu Gun: mana-mana tangan yang memegang Gun berlampu.
	klien["tool_weapon"] = {"left_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"left_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"left_hand": 100}
	klien["konsol_id"] = 0
	klien["konsol_masa"] = 0.0
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, konsol.global_position, "left_hand") \
			and not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"MP7a: server benarkan konsol disuluh lampu Gun kiri + tangan kanan kosong")
	ws.mesej.clear()
	var baki_gl := int(konsol.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 1)
	var popup_gl := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_gl = true
	_semak(int(konsol.get("baki_ketukan")) == baki_gl - 1 and not popup_gl,
		"MP7b: server benarkan harvest konsol disuluh lampu Gun kiri (baki kekal -1)")
	# Tangan kanan pegang Gun berlampu, tangan kiri kosong.
	klien["tool_weapon"] = {"right_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 100}
	klien["konsol_masa"] = 0.0
	_semak(not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"MP7c: server benarkan konsol disuluh lampu Gun kanan + tangan kiri kosong")
	ws.mesej.clear()
	var baki_gr := int(konsol.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 1)
	_semak(int(konsol.get("baki_ketukan")) == baki_gr - 1,
		"MP7d: server benarkan harvest konsol disuluh lampu Gun kanan (baki kekal -1)")
	# Gun tanpa lampu / lampu durability 0: tetap disekat + popup.
	klien["tool_weapon"] = {"right_hand": ID_GUN}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {"right_hand": 100}
	klien["konsol_masa"] = 0.0
	ws.mesej.clear()
	var baki_tl := int(konsol.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 1)
	var popup_tl := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_tl = true
	_semak(int(konsol.get("baki_ketukan")) == baki_tl and popup_tl,
		"MP7e: Gun tanpa lampu tidak menyuluh konsol -> server tolak + popup merah gelap")
	klien["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	klien["tool_weapon_dura"] = {"right_hand": 0}
	_semak(SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"MP7f: lampu Gun durability 0 tidak menyuluh konsol")
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}

	# Drill meteorit server: disuluh dibenarkan; tanpa lampu ditolak + popup.
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_DRILL}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	var bekas := Node2D.new()
	bekas.name = "MeteoriteSpawnerContainer"
	dunia.add_child(bekas)
	var spawner := Node2D.new()
	spawner.name = "SpawnerUji"
	bekas.add_child(spawner)
	var container := Node2D.new()
	container.name = "Container"
	spawner.add_child(container)
	var met := MeteorPalsu.new()
	met.name = "MeteorUji"
	met.set_meta("id_net", 7)
	container.add_child(met)
	met.global_position = Vector2(200.0, 255.0)
	await _tunggu(20)
	ws.mesej.clear()
	srv.call("_lombong_meteorit", 1, 7)
	var popup_m := _ada_popup_dalam_mesej(ws, "dark")
	_semak(met.hp == 8 and not popup_m,
		"MP8: server benarkan drill meteorit dalam gelap bila disuluh Flashlight (HP 10 -> 8)")
	# Tanpa lampu: tetap disekat + popup.
	met.hp = 10
	klien["tool_weapon"] = {"left_hand": "", "right_hand": ID_DRILL}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	ws.mesej.clear()
	srv.call("_lombong_meteorit", 1, 7)
	_semak(met.hp == 10 and _ada_popup_dalam_mesej(ws, "dark"),
		"MP8b: server tolak drill meteorit tanpa lampu + status_popup (HP kekal 10)")

	# Serangan kapak/drill ke mob server: disuluh dibenarkan; tanpa lampu ditolak.
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_DRILL}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	ws.mesej.clear()
	srv.call("_lombong_musuh", 1, 1, 1.0, false)
	_semak(mob.hp < 10 and not _ada_popup_dalam_mesej(ws, "dark"),
		"MP9: server benarkan aksi lombong ke mob bila disuluh Flashlight (HP 10 -> %d)" % mob.hp)
	mob.hp = 10
	klien["tool_weapon"] = {"left_hand": "", "right_hand": ID_DRILL}
	klien["tool_weapon_dura"] = {}
	ws.mesej.clear()
	srv.call("_lombong_musuh", 1, 1, 1.0, false)
	_semak(mob.hp == 10 and _ada_popup_dalam_mesej(ws, "dark"),
		"MP9b: server tolak aksi lombong ke mob tanpa lampu + status_popup")

	# Scrap kapal: disuluh Flashlight dibenarkan; tanpa lampu ditolak + popup.
	var kid := 55
	var kapal_asal := {
		"id": kid, "jenis": "kapal_kecil", "nama": "KapalUji",
		"pemilik": email, "x": 200.0, "y": 220.0, "rot": 0.0,
		"hp": 0.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
		"rosak": true, "rosak_masa": 0.0, "railgun_aktif": false,
		"alat_aktif": false, "scrap": false,
		"penunggang": 0, "upgrade": {}, "simpanan": [],
	}
	var kid2 := 56
	var kapal_gelap := kapal_asal.duplicate(true)
	kapal_gelap["id"] = kid2
	kapal_gelap["nama"] = "KapalUjiGelap"
	srv.set("_kapal", {kid: kapal_asal, kid2: kapal_gelap})
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	klien["tool_weapon_upgrade"] = {}
	klien["tool_weapon_dura"] = {}
	ws.mesej.clear()
	srv.call("_kapal_scrap", 1, {"kapal": kid})
	var kapal_k: Dictionary = (srv.get("_kapal") as Dictionary).get(kid, {})
	_semak(bool(kapal_k.get("scrap", false)) and not _ada_popup_dalam_mesej(ws, "scrap"),
		"MP10: server benarkan scrap kapal disuluh Flashlight")
	klien["tool_weapon"] = {"left_hand": ID_PICKAXE}
	ws.mesej.clear()
	srv.call("_kapal_scrap", 1, {"kapal": kid2})
	var kapal_g: Dictionary = (srv.get("_kapal") as Dictionary).get(kid2, {})
	_semak(not bool(kapal_g.get("scrap", false)) and _ada_popup_dalam_mesej(ws, "scrap"),
		"MP10b: server tolak scrap kapal tanpa lampu + status_popup")

	# Luar kawasan gelap: server benarkan semula.
	klien["pos"] = Vector2(1000.0, 1000.0)
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, Vector2(1000.0, 1090.0)),
		"MP11: server benarkan tembakan luar kawasan gelap")
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, Vector2(1000.0, 1030.0)),
		"MP12: server tidak sekat harvest/lombong luar kawasan gelap")


func _jalan() -> void:
	await _uji_sp()
	await _uji_server()
	print("HASIL_AQUAHUSK_GELAP=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
