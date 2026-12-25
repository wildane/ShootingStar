extends Node2D

## Ujian headless bug kapal (SP + unit server):
## 1. Masa pemandu menaiki kapal, aksi tangan mati: pistol tidak menembak,
##    drill tangan tidak melombong, kapak tangan tidak harvest.
## 2. Bila pemandu turun kapal, aksi tangan hidup semula.
## 3. Kapal lombong mine tanpa alat tangan pemandu (kosong, Drill, Pickaxe).
## 4. Kapal harvest mayat hanya bila upgrade gerudi kapal ada; tanpa upgrade
##    kapal mine meteorit sahaja.
## 5. Server: klien dalam kapal tidak boleh buat aksi tangan; butang Mining
##    Tool hidup tanpa alat tangan; snapshot alat hidup hanya bila pemandu
##    menaiki kapal.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const MAYAT := preload("res://scene/Mob/MayatHusk.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const ID_GERUDI := "item_0045"
const ID_KAPAK := "item_0044"
const ID_PISTOL := "item_0043"

var lulus: bool = true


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


class ServerUji:
	extends "res://server/server_dunia.gd"
	var kesan_disiar: Array = []
	var bunyi_disiar: Array = []

	func _siar_kesan(data: Dictionary) -> void:
		kesan_disiar.append(data.duplicate(true))

	func siar_bunyi(nama: String, posisi: Vector2, isipadu_db: float = -6.0,
			pic: float = 1.0, ada_posisi: bool = true, kecuali_id: int = -1) -> void:
		bunyi_disiar.append({"nama": nama, "x": posisi.x, "y": posisi.y})

	func _hantar(_id: int, _data: Dictionary) -> void:
		pass

	func _simpan_kapal() -> void:
		pass

	func _hantar_kapal() -> void:
		pass

	func _hantar_world() -> void:
		pass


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


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _buat_pemain(pos: Vector2) -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PlayerUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteAngkasa"
	pemain.add_child(sprite)
	var cs := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 16.0
	cs.shape = kapsul
	pemain.add_child(cs)
	add_child(pemain)
	pemain.global_position = pos
	return pemain


func _buat_meteorit(pos: Vector2) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = pos
	meteor.set("global_center_position", pos)
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	return meteor


func _buat_mayat(pos: Vector2) -> Node2D:
	var mayat: Node2D = MAYAT.instantiate()
	mayat.set("jumlah_harvest", 2)
	mayat.set("masa_muncul", 0.0)
	mayat.set("sela_harvest", 1.0)
	add_child(mayat)
	mayat.global_position = pos
	mayat.set_process(false)
	return mayat


func _buat_mob(pos: Vector2) -> MobUji:
	var mob := MobUji.new()
	add_child(mob)
	mob.global_position = pos
	return mob


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _sentuh_tangan(meteor: Node2D, mayat: Node2D, pemain: Node2D) -> void:
	meteor.set("_pemain_sentuh", pemain)
	meteor.call("_kemas_kini_lombong_pemain")
	mayat.call("_kemas_kini_pemain_harvest")


func _pistol_tembak_manual(pemain: Node2D) -> Node2D:
	var pistol := pemain.get_node_or_null("Pistol") as Node2D
	if pistol == null:
		return null
	pistol.set_process(false)
	pistol.call("_proses_auto_tembak", 1.0 / 60.0)
	return pistol


func _bil_peluru() -> int:
	var n := 0
	for anak in get_children():
		if anak is Area2D and anak.get_script() != null \
				and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
			n += 1
	return n


func _jumlah_simpanan(kapal: Node) -> int:
	var n := 0
	for entri in kapal.get("simpanan"):
		if typeof(entri) == TYPE_DICTIONARY:
			n += int((entri as Dictionary).get("kuantiti", 0))
	return n


# ==========================================================
# SP: naik/turun kapal + aksi tangan + kapal mine/harvest
# ==========================================================
func _uji_sp() -> void:
	var pos_ship := Vector2(500.0, 500.0)
	var pemain := _buat_pemain(pos_ship)
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = pos_ship
	await get_tree().process_frame
	await get_tree().process_frame

	# Naik kapal.
	kapal.call("_naik")
	var naik := await _tunggu_syarat(1500, func():
		return bool(kapal.get("_dipandu")) and not bool(kapal.get("_sedang_board")))
	_semak(naik and pemain.is_in_group("DalamKapal"),
		"K1: pemain menaiki kapal lombong")
	if not naik:
		return
	kapal.set_physics_process(false)
	kapal.set_process(false)

	# Dalam kapal: drill + kapak tangan mati.
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK})
	_semak(not EquipSenjataRef.ada_alat_untuk_aksi(pemain, "lombong")
			and not EquipSenjataRef.ada_alat_untuk_aksi(pemain, "harvest")
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "lombong") == ""
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") == "",
		"K2: dalam kapal, Drill/Pickaxe tangan tidak lagi mengaktifkan aksi")
	var meteor_tangan := _buat_meteorit(pemain.global_position + Vector2(0.0, -40.0))
	var mayat_tangan := _buat_mayat(pemain.global_position + Vector2(0.0, -20.0))
	await get_tree().process_frame
	_sentuh_tangan(meteor_tangan, mayat_tangan, pemain)
	_semak(int(meteor_tangan.get("hp")) == 10
			and not pemain.has_meta("batu_lombong_aktif")
			and not bool(meteor_tangan.get("is_being_mined")),
		"K3: dalam kapal, drill tangan tidak melombong meteorit (HP kekal 10)")
	_semak(int(mayat_tangan.call("baki_harvest")) == 2
			and not pemain.has_meta("mayat_harvest_aktif"),
		"K4: dalam kapal, kapak tangan tidak harvest mayat (baki kekal 2)")
	meteor_tangan.queue_free()
	mayat_tangan.queue_free()

	# Dalam kapal: pistol tidak menembak.
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI, "right_hand": ID_PISTOL})
	await get_tree().process_frame
	var mob := _buat_mob(pemain.global_position + Vector2(0.0, 80.0))
	await get_tree().process_frame
	var peluru_awal := _bil_peluru()
	var pistol := _pistol_tembak_manual(pemain)
	_semak(pistol != null and not pemain.has_meta("senjata_sasaran")
			and pistol.get("_sasaran") == null and _bil_peluru() == peluru_awal
			and int(mob.get("hp")) == 10,
		"K5: dalam kapal, pistol tidak membidik dan tidak menembak")
	mob.global_position = Vector2(1400.0, 700.0)

	# Kapal mine tanpa alat tangan: kosong, Drill, Pickaxe.
	EquipSenjataRef.set_slot_items(pemain, {})
	await get_tree().process_frame
	kapal.call("_togol_alat_lombong")
	_semak(bool(kapal.get("_alat_aktif")),
		"K6: tekan butang Mining Tool kapal -> alat hidup dengan tangan kosong")
	var toggle_ok := true
	for loadout in [{}, {"left_hand": ID_GERUDI}, {"right_hand": ID_KAPAK}, {}]:
		EquipSenjataRef.set_slot_items(pemain, loadout)
		await get_tree().process_frame
		if bool(kapal.get("_alat_aktif")):
			kapal.call("_togol_alat_lombong")
		kapal.call("_togol_alat_lombong")
		if not bool(kapal.get("_alat_aktif")):
			toggle_ok = false
	_semak(toggle_ok, "K7: butang Mining Tool kekal hidup ikut alat kapal, bukan alat tangan pemandu (kosong/Drill/Pickaxe)")
	var meteor_kapal := _buat_meteorit(kapal.global_position + Vector2(0.0, -(25.5 + 15.0 - 5.0)))
	await get_tree().process_frame
	_lombong(kapal, 1.1)
	_semak(int(meteor_kapal.get("hp")) == 8
			and kapal.get("_sasaran_lombong") == meteor_kapal,
		"K8: kapal mine meteorit tanpa alat tangan pemandu (HP 10 -> 8)")
	meteor_kapal.global_position = Vector2(1500.0, 1500.0)
	_lombong(kapal, 0.1)

	# Kapal harvest hanya dengan upgrade.
	var mayat_kapal := _buat_mayat(kapal.global_position + Vector2(0.0, -28.0))
	await get_tree().process_frame
	var simpanan_awal := _jumlah_simpanan(kapal)
	_lombong(kapal, 1.2)
	_semak(int(mayat_kapal.call("baki_harvest")) == 2
			and _jumlah_simpanan(kapal) == simpanan_awal
			and kapal.get("_sasaran_lombong") == null,
		"K9: kapal tanpa upgrade tidak harvest mayat (mine meteorit sahaja)")
	kapal.call("pasang_upgrade_gerudi")
	_lombong(kapal, 0.7)
	_semak(int(mayat_kapal.call("baki_harvest")) == 1
			and _jumlah_simpanan(kapal) == simpanan_awal + 1,
		"K10: kapal dengan upgrade gerudi harvest mayat (baki 2 -> 1, 1 drop ke kapal)")
	mayat_kapal.queue_free()
	await get_tree().process_frame

	# Turun kapal: aksi tangan hidup semula.
	kapal.call("_keluar")
	var turun := await _tunggu_syarat(1500, func():
		return not bool(kapal.get("_dipandu")) and not bool(kapal.get("_sedang_board"))
		)
	await get_tree().process_frame
	_semak(turun and not pemain.is_in_group("DalamKapal"),
		"K11: pemain turun dari kapal")
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK})
	await get_tree().process_frame
	_semak(EquipSenjataRef.ada_alat_untuk_aksi(pemain, "lombong")
			and EquipSenjataRef.ada_alat_untuk_aksi(pemain, "harvest"),
		"K12: selepas turun kapal, Drill/Pickaxe tangan aktif semula")
	var meteor_bawah := _buat_meteorit(pemain.global_position + Vector2(0.0, -40.0))
	var mayat_bawah := _buat_mayat(pemain.global_position + Vector2(0.0, -20.0))
	await get_tree().process_frame
	_sentuh_tangan(meteor_bawah, mayat_bawah, pemain)
	_semak(int(meteor_bawah.get("hp")) == 8
			and pemain.get_meta("batu_lombong_aktif", null) == meteor_bawah,
		"K13: selepas turun kapal, drill tangan melombong semula (HP 10 -> 8)")
	_semak(int(mayat_bawah.call("baki_harvest")) == 1
			and pemain.get_meta("mayat_harvest_aktif", null) == mayat_bawah,
		"K14: selepas turun kapal, kapak tangan harvest semula (baki 2 -> 1)")
	meteor_bawah.queue_free()
	mayat_bawah.queue_free()

	# Pistol hidup semula selepas turun.
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_PISTOL})
	var pistol_sedia := pemain.get_node_or_null("Pistol") as Node2D
	if pistol_sedia != null:
		pistol_sedia.set_process(false)
	await get_tree().process_frame
	var mob_bawah := _buat_mob(pemain.global_position + Vector2(0.0, 80.0))
	await get_tree().process_frame
	var peluru_sebelum := _bil_peluru()
	var pistol_bawah := _pistol_tembak_manual(pemain)
	_semak(pistol_bawah != null and pemain.has_meta("senjata_sasaran")
			and pistol_bawah.get("_sasaran") == mob_bawah
			and _bil_peluru() > peluru_sebelum,
		"K15: selepas turun kapal, pistol menembak semula")
	mob_bawah.queue_free()
	kapal.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


# ==========================================================
# Server: peraturan sama + snapshot nampak ikut pemandu
# ==========================================================
func _uji_server() -> void:
	NetworkManager.mod_server = true
	var srv := ServerUji.new()
	srv.name = "ServerUjiKapal"
	add_child(srv)
	srv.set_meta("server_uji", true)
	srv.set("_dunia", self)
	srv.set("_klien", {
		1: {"siap": true, "email": "p1@test", "kapal_id": 90, "dalam_kapal": true,
			"tool_weapon": {}},
		2: {"siap": true, "email": "p2@test", "kapal_id": 0, "dalam_kapal": false,
			"tool_weapon": {"right_hand": ID_GERUDI}},
		3: {"siap": true, "email": "p3@test", "kapal_id": 90, "dalam_kapal": true,
			"tool_weapon": {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK}},
	})
	var kapal := {
		"id": 90, "jenis": "kapal_lombong", "pemilik": "p1@test",
		"x": 2000.0, "y": 2000.0, "rot": 0.0, "hp": 50.0, "hp_maks": 50.0,
		"tenaga": 100.0, "tenaga_maks": 100.0, "rosak": false,
		"railgun_aktif": false, "alat_aktif": false, "penunggang": 1,
		"simpanan": [], "upgrade": {}, "menara": [0.0, 0.0],
	}
	srv.set("_kapal", {90: kapal})
	_semak(not bool(srv.call("_klien_ada_alat_untuk_aksi", 3, "lombong"))
			and not bool(srv.call("_klien_ada_alat_untuk_aksi", 3, "harvest"))
			and bool(srv.call("_klien_ada_alat_untuk_aksi", 2, "lombong")),
		"S1: server tolak aksi tangan klien dalam kapal, klien berjalan kaki kekal sah")
	srv.call("_kapal_alat", 1, {"id": 90, "aktif": true})
	_semak(bool(kapal.get("alat_aktif")),
		"S2: server hidupkan Mining Tool walaupun pemandu tangan kosong")
	var data := srv.call("_kapal_data", kapal) as Dictionary
	_semak(bool(data.get("alat_hidup", false)) and str(data.get("penunggang", "")) == "1",
		"S3: klien lain nampak aksi kapal hidup semasa pemandu menaiki kapal")
	kapal["penunggang"] = 0
	data = srv.call("_kapal_data", kapal) as Dictionary
	_semak(not bool(data.get("alat_hidup", false)),
		"S4: bila pemandu tiada dalam kapal, klien lain tidak nampak aksi kapal")

	# Server: mayat hanya sasaran kapal bila upgrade gerudi ada.
	kapal["penunggang"] = 1
	var mayat := _buat_mayat(Vector2(2000.0, 2000.0 - 28.0))
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(srv.call("_kapal_cari_lombong", kapal) != mayat,
		"S5: server tanpa upgrade gerudi tidak pilih mayat untuk kapal")
	kapal["upgrade"] = {"gerudi": 1}
	_semak(srv.call("_kapal_cari_lombong", kapal) == mayat,
		"S6: server dengan upgrade gerudi pilih mayat untuk kapal (tangan kosong)")
	mayat.queue_free()

	# Server: gerudi kapal lombong yang di-upgrade mesti tolak HP mob walaupun
	# pemandu tangan kosong. Sebelum ini _lombong_musuh menolak ketukan kerana
	# pemandu dalam kapal tiada alat tangan, jadi nombor damage keluar tetapi HP
	# mob tidak turun.
	kapal["upgrade"] = {"gerudi": 1}
	kapal["alat_aktif"] = true
	kapal["masa_lombong"] = 0.0
	var mob := _buat_mob(Vector2(2000.0, 2000.0 - 19.0))
	await get_tree().process_frame
	_semak(srv.call("_kapal_cari_lombong", kapal) == mob,
		"S7: server pilih mob hidup sebagai sasaran gerudi kapal lombong")
	srv.call("_tick_lombong_kapal", kapal, 0.5, 1)
	_semak(mob.hp == 7,
		"S8: server kapal lombong cedera mob 3 damage ikut formula SP (HP 10 -> %d)" % mob.hp)
	var kesan_mob: Dictionary = {}
	for e in srv.kesan_disiar:
		if str(e.get("kesan", "")) == "kapal_lombong_mob":
			kesan_mob = e
	_semak(int(kesan_mob.get("damage", 0)) == 3 and int(kesan_mob.get("hp", -1)) == 7
			and int(kesan_mob.get("max_hp", 0)) == 10
			and int(kesan_mob.get("musuh", 0)) == int(mob.get_meta("id_net", 0)),
		"S9: kesan MP papar damage 3 dan HP 7/10 yang sama dengan HP mob sebenar")
	# Mesej musuh daripada klien pemandu tidak boleh tambah damage berganda.
	srv.call("_lombong_musuh", 1, int(mob.get_meta("id_net", 0)), 3.0)
	_semak(mob.hp == 7,
		"S10: mesej musuh klien dalam kapal tidak tambah damage berganda (HP kekal %d)" % mob.hp)
	# Ketukan terakhir: mob mati bila HP habis.
	mob.hp = 3
	kapal["masa_lombong"] = 0.0
	srv.call("_tick_lombong_kapal", kapal, 0.5, 1)
	_semak(mob.hp == 0,
		"S11: ketukan gerudi habiskan HP mob (HP 3 -> %d)" % mob.hp)
	mob.queue_free()

	# Power Drill Lv10: formula SP beri 23 damage. Server mesti guna nilai sama,
	# bukan dipotong pada 20.
	await get_tree().process_frame
	kapal["upgrade"] = {"gerudi": 1, "power_drill": 10}
	kapal["masa_lombong"] = 0.0
	var mob_power := _buat_mob(Vector2(2000.0, 2000.0 - 19.0))
	mob_power.max_hp = 50
	mob_power.hp = 50
	await get_tree().process_frame
	srv.kesan_disiar.clear()
	srv.call("_tick_lombong_kapal", kapal, 0.5, 1)
	var kesan_power: Dictionary = {}
	for e in srv.kesan_disiar:
		if str(e.get("kesan", "")) == "kapal_lombong_mob":
			kesan_power = e
	_semak(mob_power.hp == 27 and int(kesan_power.get("damage", 0)) == 23
			and int(kesan_power.get("hp", -1)) == 27 and int(kesan_power.get("max_hp", 0)) == 50,
		"S12: Power Drill Lv10 beri 23 damage di MP sama seperti SP (HP 50 -> %d)" % mob_power.hp)
	mob_power.queue_free()

	srv.queue_free()
	NetworkManager.mod_server = false
	await get_tree().process_frame


func _jalan() -> void:
	await get_tree().process_frame
	await _uji_sp()
	await _uji_server()
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
