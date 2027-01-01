extends Node2D

## Ujian regresi tangan kosong (SP: default, MP: -- --mod=mp):
## - tangan kosong boleh mine, harvest dan scrap;
## - drop tangan kosong = floor(drop alat / 2), minimum 1 (1->1, 3->1, 4->2);
## - selang ketukan tangan kosong 2x lebih lama daripada alat;
## - Kapak tak boleh mine dan Drill tak boleh harvest (tangan penuh alat salah);
## - alat dapat drop penuh + bonus Harvest Module;
## - SP dan MP (klien + server) guna logik yang sama;
## - aksi tangan kosong tidak guna animasi alat.

const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const MAYAT := preload("res://scene/Mob/MayatHusk.tscn")
const SARANG := preload("res://scene/biome_lebah/SarangLebah.tscn")
const BATU := preload("res://scene/biome_lebah/BatuLombongBiome.tscn")
const KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const ASTRO := preload("res://scene/astro/astro2.tscn")
const STEEL := preload("res://scene/Item/0009Steel/Steel.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ID_GERUDI := "item_0045"
const ID_KAPAK := "item_0044"
const ID_GUN := "item_0043"
const ID_FLASHLIGHT := "item_0047"
const ID_STEEL := "item_0009"

class MeteorPalsu extends Node2D:
	var hp: int = 10
	func take_damage(_jatuhkan: bool = true) -> void:
		hp -= 2

class ServerUji:
	extends "res://server/server_dunia.gd"
	var kesan: Array = []

	func _siar_kesan(data: Dictionary) -> void:
		kesan.append(data.duplicate(true))

	func _hantar(_id: int, _data: Dictionary) -> void:
		pass

	func _simpan_kapal() -> void:
		pass

	func _hantar_kapal() -> void:
		pass

	func _hantar_world() -> void:
		pass

	func _simpan_klien() -> void:
		pass

	func siar_bunyi(_nama: String, _posisi: Vector2, _isipadu_db: float = -6.0,
			_pic: float = 1.0, _ada_posisi: bool = true, _kecuali_id: int = -1) -> void:
		pass

var lulus: bool = true
var mp_mode: bool = false
var _pemain_aktif: Node2D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
	else:
		NetworkManager.aktif = false
		NetworkManager.mod_server = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_pemain(pos: Vector2) -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteAngkasa"
	pemain.add_child(sprite)
	var cs := CollisionShape2D.new()
	cs.name = "CollisionShape2D"
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 16.0
	cs.shape = kapsul
	pemain.add_child(cs)
	add_child(pemain)
	pemain.global_position = pos
	_pemain_aktif = pemain
	return pemain


func _lepas_pemain(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.remove_from_group("Player")
	pemain.queue_free()
	if _pemain_aktif == pemain:
		_pemain_aktif = null


func _buat_meteor(pos: Vector2) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.global_position = pos
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set_physics_process(false)
	meteor.set_process(false)
	return meteor


func _buat_mayat(pos: Vector2, jumlah: int = 3, sela: float = 1.0, ibu: Node = null) -> Node2D:
	var mayat: Node2D = MAYAT.instantiate()
	mayat.set("jumlah_harvest", jumlah)
	mayat.set("masa_muncul", 0.0)
	mayat.set("sela_harvest", sela)
	(ibu if ibu != null else self).add_child(mayat)
	mayat.global_position = pos
	mayat.set_process(false)
	var drop := mayat.get_node_or_null("DropComponent") as DropComponent
	if drop != null:
		drop.drop_scenes = [STEEL]
		drop.drop_percentages = [100.0]
	return mayat


func _buat_batu(pos: Vector2) -> Node2D:
	var batu: Node2D = BATU.instantiate()
	add_child(batu)
	batu.global_position = pos
	batu.set_process(false)
	return batu


func _buat_sarang(pos: Vector2, madu: int = 1, ibu: Node = null) -> Node2D:
	var sarang: Node2D = SARANG.instantiate()
	sarang.set("madu_awal", madu)
	sarang.set("scene_ratu", null)
	sarang.set("sela_harvest", 1.0)
	(ibu if ibu != null else self).add_child(sarang)
	sarang.global_position = pos
	var drop := sarang.get_node_or_null("DropComponent") as DropComponent
	if drop != null:
		drop.drop_scenes = [STEEL]
		drop.drop_percentages = [100.0]
	return sarang


func _sentuh_meteor(meteor: Node2D, pemain: Node2D) -> void:
	meteor.set("_pemain_sentuh", pemain)
	meteor.call("_kemas_kini_lombong_pemain")


func _sentuh_mayat(mayat: Node2D) -> void:
	mayat.call("_kemas_kini_pemain_harvest")


func _kosongkan_inv() -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("senarai_barang", [])


func _bil_item(id: String) -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	var n: int = 0
	for e in inv.get("senarai_barang"):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _jumlah_simpanan(kapal: Node) -> int:
	var n: int = 0
	for entri in kapal.get("simpanan"):
		if typeof(entri) == TYPE_DICTIONARY:
			n += int((entri as Dictionary).get("kuantiti", 0))
	return n


func _stub_drop() -> Node2D:
	var stub := Node2D.new()
	var dc := DropComponent.new()
	dc.name = "DropComponent"
	dc.drop_scenes = [STEEL]
	dc.drop_percentages = [100.0]
	stub.add_child(dc)
	add_child(stub)
	return stub


func _jalan() -> void:
	await _uji_kongsi()
	if mp_mode:
		await _uji_mp_klien()
		await _uji_mp_server()
	else:
		await _uji_sp()
	if mp_mode:
		NetworkManager.aktif = false
		NetworkManager.is_ready = false
		NetworkManager.mod_server = false
		NetworkManager.user_id = ""
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _uji_kongsi() -> void:
	var dummy := Node2D.new()
	add_child(dummy)
	EquipSenjataRef.set_slot_items(dummy, {})
	_semak(not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "lombong")
			and not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "harvest")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest")
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == ""
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == "",
		"K1: tangan kosong tiada alat tetapi boleh mine/harvest tanpa animasi alat")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_KAPAK, "right_hand": ID_GUN})
	_semak(not EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong")
			and not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "lombong")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest"),
		"K2: Kapak + Gun (tangan penuh) tak boleh mine; Kapak masih boleh harvest")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_GERUDI, "right_hand": ID_GUN})
	_semak(not EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest")
			and not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "harvest")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong"),
		"K3: Drill + Gun (tangan penuh) tak boleh harvest; Drill masih boleh mine")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK})
	_semak(EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == "left_hand"
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == "right_hand",
		"K4: Drill + Pickaxe dua tangan boleh bekerja serentak")
	_semak(EquipSenjataRef.jumlah_drop_tangan_kosong(1) == 1
			and EquipSenjataRef.jumlah_drop_tangan_kosong(3) == 1
			and EquipSenjataRef.jumlah_drop_tangan_kosong(4) == 2,
		"K5: halving drop tangan kosong 1->1, 3->1, 4->2")
	_semak(EquipSenjataRef.jumlah_drop_untuk_aksi(1, true) == 1
			and EquipSenjataRef.jumlah_drop_untuk_aksi(3, true) == 3
			and EquipSenjataRef.jumlah_drop_untuk_aksi(4, true) == 4
			and EquipSenjataRef.jumlah_drop_untuk_aksi(4, false) == 2,
		"K6: alat dapat drop penuh (termasuk bonus modul), tangan kosong separuh")
	_semak(is_equal_approx(EquipSenjataRef.sela_aksi(1.0, true), 1.0)
			and is_equal_approx(EquipSenjataRef.sela_aksi(1.0, false), 2.0),
		"K7: selang tangan kosong 2x lebih lama daripada alat (1s -> 2s)")
	var drill = load("res://scene/Item/0045Drill/0045Drill.tscn").instantiate()
	var pickaxe = load("res://scene/Item/0044Pickaxe/0044Pickaxe.tscn").instantiate()
	_semak(str(drill.get("description")) == "Mines rock."
			and str(pickaxe.get("description")) == "Harvests corpses.",
		"K8: info item Steel Drill 'Mines rock.' dan Steel Pickaxe 'Harvests corpses.'")
	drill.free()
	pickaxe.free()
	dummy.queue_free()


func _uji_sp() -> void:
	# --- M: tangan kosong mine meteorit + sela 2x ---
	var pemain := _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {})
	var meteor := _buat_meteor(Vector2(0.0, -40.0))
	_sentuh_meteor(meteor, pemain)
	_semak(int(meteor.get("hp")) == 8 and int(meteor.get("jumlah_dilombong")) == 1
			and pemain.get_meta("batu_lombong_aktif", null) == meteor,
		"S1: SP tangan kosong mula mine meteorit (HP 10 -> 8)")
	meteor.call("_physics_process", 1.0)
	_semak(int(meteor.get("hp")) == 8,
		"S2: SP tangan kosong belum ketuk lagi selepas 1 saat")
	meteor.call("_physics_process", 1.0)
	_semak(int(meteor.get("hp")) == 6
			and pemain.get_meta("batu_lombong_aktif", null) == meteor,
		"S3: SP tangan kosong ketuk selepas 2 saat (HP 8 -> 6)")
	meteor.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Tool Drill: sela 1s, durability turun, drop penuh ---
	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI})
	meteor = _buat_meteor(Vector2(0.0, -40.0))
	_sentuh_meteor(meteor, pemain)
	meteor.call("_physics_process", 1.0)
	_semak(int(meteor.get("hp")) == 6
			and int(EquipSenjataRef.data_slot(pemain, "left_hand").get("durability", 0)) == 99,
		"S4: SP Drill ketuk selepas 1 saat dan durability 100 -> 99")
	meteor.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- T: tangan kosong harvest mayat + sela 2x + drop halving ---
	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {})
	_kosongkan_inv()
	var mayat := _buat_mayat(Vector2(0.0, -20.0), 3, 1.0)
	_sentuh_mayat(mayat)
	_semak(int(mayat.call("baki_harvest")) == 2
			and pemain.get_meta("mayat_harvest_aktif", null) == mayat
			and _bil_item(ID_STEEL) == 1,
		"S5: SP tangan kosong harvest mayat (baki 3 -> 2, drop 1)")
	mayat.call("_process", 1.0)
	_semak(int(mayat.call("baki_harvest")) == 2,
		"S6: SP tangan kosong belum harvest lagi selepas 1 saat")
	mayat.call("_process", 1.0)
	_semak(int(mayat.call("baki_harvest")) == 1,
		"S7: SP tangan kosong harvest selepas 2 saat (baki 2 -> 1)")
	mayat.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Tool Pickaxe: sela 1s, durability turun, drop penuh ---
	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK})
	_kosongkan_inv()
	mayat = _buat_mayat(Vector2(0.0, -20.0), 3, 1.0)
	_sentuh_mayat(mayat)
	_semak(int(mayat.call("baki_harvest")) == 2
			and int(EquipSenjataRef.data_slot(pemain, "right_hand").get("durability", 0)) == 99
			and _bil_item(ID_STEEL) == 1,
		"S8: SP Pickaxe harvest mayat (baki 3 -> 2, durability 100 -> 99, drop 1)")
	mayat.call("_process", 1.0)
	_semak(int(mayat.call("baki_harvest")) == 1
			and _bil_item(ID_STEEL) == 2,
		"S9: SP Pickaxe harvest selepas 1 saat (baki 2 -> 1, drop 2)")
	mayat.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Sarang lebah: tool 3 drop, tangan kosong 1 drop ---
	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {})
	_kosongkan_inv()
	var sarang := _buat_sarang(Vector2.ZERO, 1)
	sarang.set("_pemain_harvest", pemain)
	sarang.set("_pemain_di_dalam", true)
	sarang.call("harvest")
	_semak(bool(sarang.get("habis")) and _bil_item(ID_STEEL) == 1,
		"S10: SP tangan kosong habiskan sarang -> 3 drop alat jadi 1 (%d)" % _bil_item(ID_STEEL))
	sarang.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK})
	_kosongkan_inv()
	sarang = _buat_sarang(Vector2.ZERO, 1)
	sarang.set("_pemain_harvest", pemain)
	sarang.set("_pemain_di_dalam", true)
	sarang.call("harvest")
	_semak(bool(sarang.get("habis")) and _bil_item(ID_STEEL) == 3
			and int(EquipSenjataRef.data_slot(pemain, "right_hand").get("durability", 0)) == 99,
		"S11: SP Pickaxe habiskan sarang -> 3 drop penuh + durability turun (%d)" % _bil_item(ID_STEEL))
	sarang.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Batu lombong biome: tangan kosong mine, sela 2x ---
	pemain = _buat_pemain(Vector2.ZERO)
	EquipSenjataRef.set_slot_items(pemain, {})
	var batu := _buat_batu(Vector2(0.0, -40.0))
	batu.call("_on_masuk", pemain)
	_semak(int(batu.get("hp")) == 4 and bool(batu.get("is_being_mined")),
		"S12: SP tangan kosong mula mine batu lombong (HP 5 -> 4)")
	batu.call("_process", 1.0)
	_semak(int(batu.get("hp")) == 4,
		"S13: SP tangan kosong batu belum ketuk lagi selepas 1 saat")
	batu.call("_process", 1.0)
	_semak(int(batu.get("hp")) == 3,
		"S14: SP tangan kosong batu ketuk selepas 2 saat (HP 4 -> 3)")
	batu.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Scrap: tangan kosong boleh scrap kapal rosak ---
	pemain = _buat_pemain(Vector2(0.0, 26.0))
	EquipSenjataRef.set_slot_items(pemain, {})
	var kapal: Node2D = KAPAL.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2.ZERO
	kapal.set_physics_process(false)
	kapal.set_process(false)
	await get_tree().process_frame
	kapal.call("take_damage", 50.0)
	await get_tree().process_frame
	kapal.call("_on_scrap")
	_semak(bool(kapal.get("_sedang_scrap")),
		"S15: SP tangan kosong boleh scrap kapal rosak")
	kapal.queue_free()
	_lepas_pemain(pemain)
	await get_tree().process_frame

	# --- Animasi alat: tangan kosong tiada animasi, tool ada ---
	var astro: Node2D = ASTRO.instantiate()
	add_child(astro)
	await get_tree().process_frame
	astro.set_meta("local", true)
	EquipSenjataRef.set_slot_items(astro, {})
	var mayat_tanda := Node2D.new()
	add_child(mayat_tanda)
	astro.set_meta("mayat_harvest_aktif", mayat_tanda)
	var alat_visual := astro.get_node_or_null("SpriteAlat") as Sprite2D
	if alat_visual != null:
		alat_visual.set_process(false)
		alat_visual.call("_process", 0.01)
		var kosong_tak_nampak := not alat_visual.visible
		EquipSenjataRef.set_slot_items(astro, {"right_hand": ID_KAPAK})
		alat_visual.call("_process", 0.01)
		_semak(kosong_tak_nampak and alat_visual.visible,
			"S16: tangan kosong tiada animasi Pickaxe; Pickaxe di tangan papar animasi")
	astro.remove_meta("mayat_harvest_aktif")
	var sm = astro.get_node_or_null("StateMachine")
	if sm != null:
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await get_tree().process_frame
		EquipSenjataRef.set_slot_items(astro, {})
		var batu_tanda := Node2D.new()
		add_child(batu_tanda)
		astro.set_meta("batu_lombong_aktif", batu_tanda)
		var lombong_visual := astro.get_node_or_null("SpriteLombong") as Sprite2D
		if lombong_visual != null:
			lombong_visual.set_process(false)
			lombong_visual.call("_process", 0.016)
			var kosong_lombong := not lombong_visual.visible
			EquipSenjataRef.set_slot_items(astro, {"left_hand": ID_GERUDI})
			lombong_visual.call("_process", 0.016)
			_semak(kosong_lombong and lombong_visual.visible,
				"S17: tangan kosong tiada animasi Drill; Drill di tangan papar animasi")
		batu_tanda.queue_free()
	mayat_tanda.queue_free()
	astro.queue_free()
	await get_tree().process_frame

	# --- Tool + Harvest Module: alat dapat drop penuh + bonus modul ---
	var kapal_lombong: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal_lombong)
	await get_tree().process_frame
	kapal_lombong.set_physics_process(false)
	kapal_lombong.set_process(false)
	var stub := _stub_drop()
	for _i in 4:
		kapal_lombong.call("_beri_hasil", stub)
	var tanpa_modul := _jumlah_simpanan(kapal_lombong)
	(kapal_lombong.get("simpanan") as Array).clear()
	kapal_lombong.call("naik_level_upgrade", "harvest_module")
	kapal_lombong.set("_hasil_terkumpul", 0.0)
	for _i in 4:
		kapal_lombong.call("_beri_hasil", stub)
	var dengan_modul := _jumlah_simpanan(kapal_lombong)
	_semak(tanpa_modul == 4 and dengan_modul == 5,
		"S18: tool kapal dapat drop penuh; Harvest Module Lv1 4 ketukan -> 5 drop (%d/%d)"
		% [tanpa_modul, dengan_modul])
	kapal_lombong.queue_free()
	stub.queue_free()
	await get_tree().process_frame


func _uji_mp_klien() -> void:
	var pemain := _buat_pemain(Vector2(0.0, 500.0))
	EquipSenjataRef.set_slot_items(pemain, {})
	var mayat := _buat_mayat(Vector2(0.0, 480.0), 3, 1.0)
	mayat.set_meta("dari_server", true)
	mayat.set_process(false)
	await get_tree().process_frame
	var mw := Node2D.new()
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.set("_mayat_server", {"7": mayat})
	mw.set("_sentuh_mayat", {})
	mw.call("_kemas_kini_harvest_mayat")
	var id_meta: bool = pemain.has_meta("mayat_harvest_aktif") \
		and pemain.get_meta("mayat_harvest_aktif") == mayat
	var sela_kosong: float = float((mw.get("_sentuh_mayat") as Dictionary).get("7", 0.0)) \
		- Time.get_ticks_msec() / 1000.0
	_semak(id_meta and sela_kosong >= 1.9,
		"M1: MP klien tangan kosong boleh harvest mayat dan jadual 2x (%.2f s)" % sela_kosong)
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK})
	mw.set("_sentuh_mayat", {})
	mw.call("_kemas_kini_harvest_mayat")
	var sela_alat: float = float((mw.get("_sentuh_mayat") as Dictionary).get("7", 0.0)) \
		- Time.get_ticks_msec() / 1000.0
	_semak(sela_alat >= 0.9 and sela_alat < 1.5,
		"M2: MP klien Pickaxe jadual 1x (%.2f s)" % sela_alat)
	# Kapak + Gun (tangan penuh) tidak boleh mine; tangan kosong boleh.
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_KAPAK, "right_hand": ID_GUN})
	var meteor := _buat_meteor(Vector2(0.0, 470.0))
	mw.set("_meteorit", {"3": meteor})
	_semak(not bool(mw.call("_pemain_sentuh_meteorit", pemain, meteor)),
		"M3: MP klien Kapak + Gun tidak boleh mine")
	EquipSenjataRef.set_slot_items(pemain, {})
	_semak(bool(mw.call("_pemain_sentuh_meteorit", pemain, meteor)),
		"M4: MP klien tangan kosong boleh mine meteorit")
	_semak(not bool(mw.call("_lombong_berjalan_kaki", {
			"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "",
			"meteorit": 3, "alat": false}))
			and bool(mw.call("_lombong_berjalan_kaki", {
				"hidup": true, "menyentuh": true, "warna": "", "warna_alur": "",
				"meteorit": 3, "alat": true})),
		"M5: MP klien animasi far-player lombong ikut flag alat")
	# Pistol + lampu suluh (dua tangan penuh, tiada Drill): klien mesti tolak
	# lombong sama seperti SP.
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN})
	var keadaan_pl: Dictionary = mw.call("_keadaan_lombong_sendiri", pemain)
	_semak(not bool(mw.call("_pemain_sentuh_meteorit", pemain, meteor))
			and not bool(keadaan_pl.get("hidup", true))
			and not EquipSenjataRef.boleh_aksi_tangan(pemain, "lombong"),
		"M6: MP klien pistol + lampu suluh tidak boleh mine (sama dengan SP)")
	mw.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()
	mayat.queue_free()
	meteor.queue_free()
	await get_tree().process_frame


func _buat_rekod_klien(email: String, pos: Vector2, tool: Dictionary, dura: Dictionary = {}) -> Dictionary:
	return {
		"jenis_sambungan": "ws", "ws": null, "enet_id": 0,
		"pos": pos, "pos_dihantar": true, "lokasi": pos,
		"nama": "Uji", "state": "base", "rot": 0.0, "rot_visual": 0.0,
		"bergerak": false, "siap": true, "putus": false, "putus_masa": 0,
		"email": email, "masa_mula": Time.get_ticks_msec(),
		"masa_aktiviti": Time.get_ticks_msec(), "menunggu_pong": false,
		"lombong": {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": "", "alat": false},
		"vital_masa": 0, "drone": -1, "drone_cooldown": 0.0,
		"dalam_kapal": false, "jantina": "lelaki", "kepala": 87,
		"aurora": 0, "peralatan": {}, "tool_weapon": tool,
		"peralatan_dura": {}, "tool_weapon_dura": dura,
		"tool_weapon_upgrade": {}, "equip_rev": 0,
		"mayat_id": 0, "mayat_masa": 0.0,
		"sarang_id": 0, "sarang_masa": 0.0,
		"ship_cooldown": 0.0, "kapal_id": 0,
	}


func _uji_mp_server() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	var dunia := Node2D.new()
	dunia.name = "DuniaUji"
	add_child(dunia)
	var srv = ServerUji.new()
	srv.name = "ServerUjiTanganKosong"
	add_child(srv)
	srv.set("_dunia", dunia)
	var pemain_pos := Vector2.ZERO
	if true:
		pemain_pos = Vector2.ZERO
	var email_kosong := "kosong@test.com"
	var email_alat := "alat@test.com"
	var email_sarang_kosong := "sarang_kosong@test.com"
	var email_sarang_alat := "sarang_alat@test.com"
	srv.set("_klien", {
		1: _buat_rekod_klien(email_kosong, Vector2.ZERO, {}),
		2: _buat_rekod_klien(email_alat, Vector2.ZERO, {"right_hand": ID_KAPAK}, {"right_hand": 100}),
		3: _buat_rekod_klien(email_sarang_kosong, Vector2.ZERO, {}),
		4: _buat_rekod_klien(email_sarang_alat, Vector2.ZERO, {"right_hand": ID_KAPAK}, {"right_hand": 100}),
		5: _buat_rekod_klien("kapal@test", Vector2.ZERO, {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK}),
	})
	(srv.get("_klien")[5] as Dictionary)["dalam_kapal"] = true
	srv.set("_inventori_klien", {
		email_kosong: [], email_alat: [],
		email_sarang_kosong: [], email_sarang_alat: [],
	})
	srv.set("_vital_klien", {
		email_kosong: srv.call("_vital_lalai"),
		email_alat: srv.call("_vital_lalai"),
		email_sarang_kosong: srv.call("_vital_lalai"),
		email_sarang_alat: srv.call("_vital_lalai"),
	})
	srv.set("_lokasi_klien", {})
	srv.set("_proksi_pemain", {})

	# Server: tangan kosong boleh aksi; kapak+gun tak boleh mine; drill+gun tak boleh harvest.
	srv.set("_klien", (srv.get("_klien") as Dictionary))
	var rec_kapak_gun := _buat_rekod_klien("kg@test.com", Vector2.ZERO, {"left_hand": ID_KAPAK, "right_hand": ID_GUN})
	var rec_drill_gun := _buat_rekod_klien("dg@test.com", Vector2.ZERO, {"left_hand": ID_GERUDI, "right_hand": ID_GUN})
	(srv.get("_klien") as Dictionary)[6] = rec_kapak_gun
	(srv.get("_klien") as Dictionary)[7] = rec_drill_gun
	_semak(bool(srv.call("_klien_boleh_aksi_tangan", 1, "lombong"))
			and bool(srv.call("_klien_boleh_aksi_tangan", 1, "harvest"))
			and not bool(srv.call("_klien_boleh_aksi_tangan", 6, "lombong"))
			and bool(srv.call("_klien_boleh_aksi_tangan", 6, "harvest"))
			and not bool(srv.call("_klien_boleh_aksi_tangan", 7, "harvest"))
			and bool(srv.call("_klien_boleh_aksi_tangan", 7, "lombong"))
			and not bool(srv.call("_klien_boleh_aksi_tangan", 5, "lombong")),
		"S1: server guna peraturan sama (kosong boleh; kapak tak mine; drill tak harvest; dalam kapal tolak)")

	# Server mayat: tangan kosong drop 1 + sela 2x; Pickaxe drop 1 + sela 1x + durability.
	var mayat1 := _buat_mayat(Vector2(0.0, -20.0), 3, 1.0, dunia)
	var mayat2 := _buat_mayat(Vector2(0.0, -20.0), 3, 1.0, dunia)
	await get_tree().process_frame
	var id_m1 := int(srv.call("_pastikan_id_mayat", mayat1))
	var id_m2 := int(srv.call("_pastikan_id_mayat", mayat2))
	srv.call("_lombong_mayat", 1, id_m1)
	var inv1: Array = (srv.get("_inventori_klien") as Dictionary).get(email_kosong, [])
	var n_inv1: int = int((inv1[0] as Dictionary).get("kuantiti", 0)) if inv1.size() > 0 else 0
	var kesan_m1: Dictionary = {}
	for k in srv.get("kesan"):
		if str((k as Dictionary).get("kesan", "")) == "mayat_harvest":
			kesan_m1 = k
	_semak(int(mayat1.call("baki_harvest")) == 2 and n_inv1 == 1
			and not bool(kesan_m1.get("alat", true))
			and absf(float(kesan_m1.get("sela_harvest", 0.0)) - 2.0) < 0.01,
		"S2: server mayat tangan kosong -> drop 1, sela 2s, alat=false")
	(srv.get("kesan") as Array).clear()
	srv.call("_lombong_mayat", 2, id_m2)
	var inv2: Array = (srv.get("_inventori_klien") as Dictionary).get(email_alat, [])
	var n_inv2: int = int((inv2[0] as Dictionary).get("kuantiti", 0)) if inv2.size() > 0 else 0
	var kesan_m2: Dictionary = {}
	for k in srv.get("kesan"):
		if str((k as Dictionary).get("kesan", "")) == "mayat_harvest":
			kesan_m2 = k
	var dura_m2: Dictionary = ((srv.get("_klien") as Dictionary)[2] as Dictionary).get("tool_weapon_dura", {})
	_semak(int(mayat2.call("baki_harvest")) == 2 and n_inv2 == 1
			and int(dura_m2.get("right_hand", 0)) == 99
			and bool(kesan_m2.get("alat", false))
			and absf(float(kesan_m2.get("sela_harvest", 0.0)) - 1.0) < 0.01,
		"S3: server mayat Pickaxe -> drop 1, sela 1s, durability 99, alat=true")
	mayat1.queue_free()
	mayat2.queue_free()
	await get_tree().process_frame

	# Server sarang: tangan kosong 3->1 drop + sela 2x; Pickaxe 3 drop + sela 1x.
	(srv.get("kesan") as Array).clear()
	var sarang1 := _buat_sarang(Vector2.ZERO, 1, dunia)
	sarang1.set_meta("id_net", 11)
	sarang1.set("_pemain_harvest", null)
	var sarang2 := _buat_sarang(Vector2.ZERO, 1, dunia)
	sarang2.set_meta("id_net", 12)
	sarang2.set("_pemain_harvest", null)
	await get_tree().process_frame
	srv.call("_lombong_sarang", 3, 11)
	var inv3: Array = (srv.get("_inventori_klien") as Dictionary).get(email_sarang_kosong, [])
	var n_inv3: int = 0
	for e in inv3:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_STEEL:
			n_inv3 += int(e.get("kuantiti", 0))
	var kesan_s1: Dictionary = {}
	for k in srv.get("kesan"):
		if str((k as Dictionary).get("kesan", "")) == "sarang_harvest":
			kesan_s1 = k
	_semak(bool(sarang1.get("habis")) and n_inv3 == 1
			and not bool(kesan_s1.get("alat", true))
			and absf(float(kesan_s1.get("sela_harvest", 0.0)) - 2.0) < 0.01,
		"S4: server sarang tangan kosong -> 3 drop jadi 1, sela 2s, alat=false")
	(srv.get("kesan") as Array).clear()
	srv.call("_lombong_sarang", 4, 12)
	var inv4: Array = (srv.get("_inventori_klien") as Dictionary).get(email_sarang_alat, [])
	var n_inv4: int = 0
	for e in inv4:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_STEEL:
			n_inv4 += int(e.get("kuantiti", 0))
	var kesan_s2: Dictionary = {}
	for k in srv.get("kesan"):
		if str((k as Dictionary).get("kesan", "")) == "sarang_harvest":
			kesan_s2 = k
	var dura_s2: Dictionary = ((srv.get("_klien") as Dictionary)[4] as Dictionary).get("tool_weapon_dura", {})
	_semak(bool(sarang2.get("habis")) and n_inv4 == 3
			and int(dura_s2.get("right_hand", 0)) == 99
			and bool(kesan_s2.get("alat", false))
			and absf(float(kesan_s2.get("sela_harvest", 0.0)) - 1.0) < 0.01,
		"S5: server sarang Pickaxe -> 3 drop penuh, sela 1s, durability 99, alat=true")
	sarang1.queue_free()
	sarang2.queue_free()

	# Server meteor: proksi pemain (group Player, tiada equipment) tidak boleh
	# mencetuskan lombong tempatan di dunia server; HP hanya berubah melalui
	# mesej "lombong" yang sah.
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
	met.set_meta("id_net", 77)
	container.add_child(met)
	met.global_position = Vector2(0.0, -40.0)
	var drop_met := DropComponent.new()
	drop_met.name = "DropComponent"
	drop_met.drop_scenes = [STEEL]
	drop_met.drop_percentages = [100.0]
	met.add_child(drop_met)
	await get_tree().process_frame
	(srv.get("kesan") as Array).clear()
	(srv.get("_inventori_klien") as Dictionary)[email_kosong] = []
	srv.call("_lombong_meteorit", 1, 77)
	_semak(met.hp == 8 and str(make_met_ok(srv, email_kosong)),
		"S6: server meteor tangan kosong boleh mine (HP 10 -> 8, drop 1)")

	# Server: proksi pemain dalam group Player (tiada meta local/equipment)
	# tidak boleh menjalankan lombong tempatan pada meteorit sebenar.
	var met_nyata: Node2D = METEORIT.instantiate()
	dunia.add_child(met_nyata)
	met_nyata.global_position = Vector2(40.0, -80.0)
	met_nyata.set("speed", 0.0)
	met_nyata.set("rotation_speed", 0.0)
	met_nyata.set_physics_process(false)
	met_nyata.set_process(false)
	met_nyata.set_meta("id_net", 78)
	var drop_nyata := DropComponent.new()
	drop_nyata.name = "DropComponent"
	drop_nyata.drop_scenes = [STEEL]
	drop_nyata.drop_percentages = [100.0]
	met_nyata.add_child(drop_nyata)
	await get_tree().process_frame
	var proksi := Node2D.new()
	proksi.add_to_group("Player")
	add_child(proksi)
	proksi.global_position = Vector2(40.0, -40.0)
	met_nyata.call("_on_objek_masuk", proksi)
	met_nyata.call("_kemas_kini_lombong_pemain")
	await get_tree().process_frame
	_semak(int(met_nyata.get("hp")) == 10
			and not bool(met_nyata.get("is_being_mined"))
			and met_nyata.get("_pemain_sentuh") == null,
		"S7: server abaikan sentuhan proksi Player pada meteorit (tiada lombong/drop tempatan server)")
	proksi.queue_free()
	met_nyata.queue_free()

	# Server: pistol + lampu suluh (dua tangan penuh) ditolak walaupun klien
	# menghantar mesej "lombong".
	var email_pl := "pistol.lampu@test.com"
	(srv.get("_klien") as Dictionary)[8] = _buat_rekod_klien(
		email_pl, Vector2(40.0, -80.0), {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN})
	(srv.get("_inventori_klien") as Dictionary)[email_pl] = []
	var met_pl: Node2D = METEORIT.instantiate()
	dunia.add_child(met_pl)
	met_pl.global_position = Vector2(80.0, -120.0)
	met_pl.set("speed", 0.0)
	met_pl.set("rotation_speed", 0.0)
	met_pl.set_physics_process(false)
	met_pl.set_process(false)
	met_pl.set_meta("id_net", 79)
	var drop_pl := DropComponent.new()
	drop_pl.name = "DropComponent"
	drop_pl.drop_scenes = [STEEL]
	drop_pl.drop_percentages = [100.0]
	met_pl.add_child(drop_pl)
	await get_tree().process_frame
	srv.call("_lombong_meteorit", 8, 79)
	_semak(int(met_pl.get("hp")) == 10
			and ((srv.get("_inventori_klien") as Dictionary).get(email_pl, []) as Array).is_empty(),
		"S8: server tolak lombong pistol + lampu suluh (HP kekal 10, tiada drop)")
	met_pl.queue_free()
	srv.queue_free()
	dunia.queue_free()
	await get_tree().process_frame


func make_met_ok(srv, email: String) -> String:
	var inv: Array = (srv.get("_inventori_klien") as Dictionary).get(email, [])
	var n := 0
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_STEEL:
			n += int(e.get("kuantiti", 0))
	return "ok" if n == 1 else ""
