extends Node2D

## Ujian headless lapisan kawasan TheAquaHusk:
## - Pemain luar/bumbung (ID 0) boleh jalan ke bumbung tanpa block; dinding
##   dalam (layer 6 / bit 32) masih block pemain ID 1.
## - Tangga bumbung turun/naik tukar ID + posisi dengan animasi, tak berulang.
## - Pintu bawah tengah ditutup sepenuhnya (tiada masuk/keluar); hanya tangga
##   bumbung menukar ID 0 <-> 1.
## - Mob TheAquaHusk (ID 1) hanya sasarkan pemain ID 1; pemain ID 0 bumbung
##   tak disasarkan, tak cedera lendir/tembakan.
## - Kegelapan hanya aktif untuk pemain ID 1.
## - Reset ID 0 + mask 154 bila respawn/pulih.
## - Server MP sahkan klien di trigger sebelum tukar lapisan; tembakan ikut
##   lapisan penembak/sasaran.

const AQUA_SCENE := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const HUSK_SCENE := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const LENDIR_SCENE := preload("res://scene/Mob/HuskLurker/Lendir.tscn")
const DRONE_BULLET := preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const SasaranRef := preload("res://scene/Mob/SasaranPemain.gd")
const FootstepRef := preload("res://scene/astro/FootstepComponent.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const GALAXY_SCENE := preload("res://scene/GalaxyFish/GalaxyFish.tscn")
const PUTTER_SCENE := preload("res://scene/Mob/PutterFish/PutterFish.tscn")
const PIRANHA_SCENE := preload("res://scene/Mob/Piranha/Piranha.tscn")
const BEG_SCRIPT := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const DRONE_SCENE := preload("res://scene/WeaponAttachment/Drone/Drone.tscn")
const ITEM_SCENE := preload("res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn")
const KESAN_TELEPORT := preload("res://scene/level_3/build_system/doorway/KesanTeleport.gd")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")

const OFFSET := Vector2(-312.0, -992.0)
const MASK_LUAR := 154
const MASK_DALAM := 186
const ID_GUN := "item_0043"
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

var lulus: bool = true
var _pemain: CharacterBody2D = null
var _aqua: Node2D = null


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


func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())


func _buat_aqua() -> Node2D:
	var aqua := AQUA_SCENE.instantiate() as Node2D
	for nama in ["HuskLurkerSpawner1", "HuskLurkerSpawner2", "HuskLurkerSpawner3",
			"BrokenWallConsoleSpawner1", "BrokenWallConsoleSpawner2", "BrokenWallConsoleSpawner3"]:
		var sp := aqua.get_node_or_null(nama)
		if sp != null and "is_loaded_from_save" in sp:
			sp.set("is_loaded_from_save", true)
	var boss := aqua.get_node_or_null("AquaHuskMiniBoss")
	if boss != null:
		boss.set_physics_process(false)
		boss.set_process(false)
		aqua.remove_child(boss)
		boss.queue_free()
	aqua.position = OFFSET
	add_child(aqua)
	aqua.set_process(false)
	for nama in ["TanggaBumbung", "TanggaBawah", "PintuBawah"]:
		var n := aqua.get_node_or_null(nama)
		if n != null:
			n.set_process(false)
	return aqua


func _buat_pemain(pos: Vector2) -> CharacterBody2D:
	var p := ASTRO_SCENE.instantiate() as CharacterBody2D
	p.set_meta("local", true)
	add_child(p)
	p.global_position = pos
	p.rotation = 0.0
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.set_process_input(false)
		sm.set_process_unhandled_input(false)
	p.set_physics_process(false)
	return p


func _kena_badan(badan: CollisionObject2D, titik: Vector2, mask: int) -> bool:
	var params := PhysicsShapeQueryParameters2D.new()
	var bulat := CircleShape2D.new()
	bulat.radius = 6.0
	params.shape = bulat
	params.transform = Transform2D(0.0, titik)
	params.collision_mask = mask
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hits: Array = get_world_2d().direct_space_state.intersect_shape(params, 16)
	for h in hits:
		if h.get("collider") == badan:
			return true
	return false


func _jalan() -> void:
	_aqua = _buat_aqua()
	_pemain = _buat_pemain(OFFSET + Vector2(-200.0, 120.0))
	await _tunggu(150)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 1) Node lapisan dan dinding dalam.
	var lapisan := _aqua.get_node_or_null("LapisanKawasan")
	var badan_dinding := _aqua.get_node_or_null("StaticBody2D2") as StaticBody2D
	_semak(lapisan != null and int(lapisan.get("id_kawasan")) == 1,
		"L1: nod LapisanKawasan wujud dengan id_kawasan 1")
	_semak(badan_dinding != null and badan_dinding.collision_layer == 32,
		"L2: StaticBody2D2 pada layer 6 kawasan dalam (32)")
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 and _pemain.collision_mask == MASK_LUAR,
		"L3: pemain mula ID 0 dan mask 154")

	# 2) Pemain luar jalan masuk ke bumbung tanpa block (ID 0 mask 154).
	var mula_roof := OFFSET + Vector2(-150.0, 120.0)
	_pemain.global_position = mula_roof
	await get_tree().physics_frame
	var halang_roof := _pemain.move_and_collide(Vector2(420.0, 0.0), true)
	_semak(halang_roof == null,
		"L4: pemain ID 0 jalan melintasi kawasan bumbung tanpa tersekat")

	# Dinding dalam masih block pemain ID 1.
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 1 and _pemain.collision_mask == MASK_DALAM,
		"L5: tetapkan ID 1 tambah bit layer 32 pada mask (186)")
	_pemain.global_position = OFFSET + Vector2(-90.0, 560.0)
	await get_tree().physics_frame
	_pemain.global_position = OFFSET + Vector2(-90.0, 560.0)
	await get_tree().physics_frame
	var halang_dinding := _pemain.move_and_collide(Vector2(160.0, 0.0), true)
	_semak(halang_dinding != null and int(halang_dinding.get_collider().get_instance_id()) == badan_dinding.get_instance_id(),
		"L6: dinding dalam block pemain ID 1")
	# Pemain ID 0 di titik yang sama tidak kena block.
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(-90.0, 560.0)
	await get_tree().physics_frame
	var halang_luar := _pemain.move_and_collide(Vector2(160.0, 0.0), true)
	_semak(halang_luar == null and _pemain.collision_mask == MASK_LUAR,
		"L7: pemain ID 0 lepas dinding dalam (mask 154)")
	_pemain.global_position = OFFSET + Vector2(200.0, 120.0)

	# 3) Kegelapan ikut ID lapisan.
	var kanvas = _aqua.get("kanvas_gelap")
	var penutup = _aqua.get("penutup_luar")
	var bumbung = _aqua.get("bumbung")
	_aqua.call("_kemas_kini", 0.05)
	_semak(not bool(_aqua.get("dalam_kawasan_semasa")) and kanvas != null and not kanvas.visible
			and penutup != null and not penutup.visible and bumbung != null and bumbung.visible,
		"G1: ID 0 di bumbung -> gelap/penutup luar tidak aktif, bumbung kelihatan")
	# ID 0 walaupun berada di dalam rect KawasanGelap: tetap tidak gelap.
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)
	_aqua.call("_kemas_kini", 0.05)
	_semak(not bool(_aqua.get("dalam_kawasan_semasa")),
		"G2: gelap ikut ID lapisan, bukan posisi rect (ID 0 dalam rect tetap terang)")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_aqua.call("_kemas_kini", 0.05)
	_semak(bool(_aqua.get("dalam_kawasan_semasa")) and kanvas.visible and penutup.visible
			and not bumbung.visible,
		"G3: ID 1 -> gelap, penutup luar aktif, bumbung tersorok")
	_pemain.reset_lapisan_kawasan()
	_aqua.call("_kemas_kini", 0.05)
	_semak(not bool(_aqua.get("dalam_kawasan_semasa")) and not penutup.visible,
		"G4: reset ke ID 0 pulihkan visual terang")
	# Bunyi tapak kaki atas bumbung ID 0 guna bunyi besi (bukan pasir).
	_pemain.global_position = OFFSET + Vector2(200.0, 120.0)
	_pemain.reset_lapisan_kawasan()
	var langkah = FootstepRef.new()
	var bunyi_roof: bool = bool(langkah.call("_atas_bumbung_aqua", _pemain))
	_pemain.tetapkan_id_lapisan_kawasan(1)
	var bunyi_dalam: bool = bool(langkah.call("_atas_bumbung_aqua", _pemain))
	langkah.free()
	_pemain.reset_lapisan_kawasan()
	_semak(bunyi_roof and not bunyi_dalam,
		"G5: tapak kaki ID 0 atas bumbung guna bunyi besi; ID 1 tidak")

	# 4) Mob hanya sasar player ID sama.
	var husk := HUSK_SCENE.instantiate() as CharacterBody2D
	husk.add_to_group("MobTheAquaHusk")
	husk.set_physics_process(false)
	husk.set_process(false)
	add_child(husk)
	husk.global_position = OFFSET + Vector2(200.0, 160.0)
	await get_tree().physics_frame
	_pemain.global_position = OFFSET + Vector2(200.0, 120.0)
	_semak(SasaranRef.cari(get_tree(), husk) == null,
		"M1: mob TheAquaHusk (ID 1) tidak sasarkan player bumbung ID 0")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_semak(SasaranRef.cari(get_tree(), husk) == _pemain,
		"M2: mob TheAquaHusk masih sasarkan player ID 1")
	# Lendir mob bawah (ID 1) tidak cedera player bumbung ID 0.
	_pemain.reset_lapisan_kawasan()
	var hc := _pemain.get_node("HealthComponent")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	var lendir = LENDIR_SCENE.instantiate()
	lendir.set_physics_process(false)
	add_child(lendir)
	lendir.set("kerosakan", 1)
	lendir.set("id_lapisan_penembak", 1)
	var lendir_kena_roof: bool = bool(lendir.call("_cuba_kena_badan", _pemain))
	_semak(not lendir_kena_roof and int(hc.get("hp")) == 10,
		"M3: lendir mob bawah tidak cedera player bumbung ID 0")
	lendir.queue_free()
	# Tembakan player bumbung tidak kena mob dalam.
	var bullet := DRONE_BULLET.instantiate() as Area2D
	bullet.set_meta("pemain_penembak", _pemain)
	add_child(bullet)
	husk.set("hp", 10)
	var borel_hp_sebelum := int(husk.get("hp"))
	bullet.call("_on_body_entered", husk)
	_semak(int(husk.get("hp")) == borel_hp_sebelum,
		"M4: peluru player bumbung(ID 0) tidak cedera mob dalam(ID 1)")
	_semak(not SuluhanRef.tembakan_boleh_mengenai(_pemain, husk, "right_hand"),
		"M5: semakan tembakan player bumbung ke mob dalam ditolak")
	bullet.queue_free()
	husk.queue_free()
	await _tunggu(30)
	# Mob biasa di luar (ID 0) masih sasarkan player luar (ID 0).
	var husk_luar := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_luar.set_physics_process(false)
	husk_luar.set_process(false)
	add_child(husk_luar)
	husk_luar.global_position = OFFSET + Vector2(1200.0, 1200.0)
	_pemain.global_position = OFFSET + Vector2(1200.0, 1160.0)
	await get_tree().physics_frame
	_semak(SasaranRef.cari(get_tree(), husk_luar) == _pemain,
		"M6: mob luar ID 0 kekal sasarkan player luar ID 0")
	husk_luar.queue_free()

	# 4b) Bug 1: player ID 0 atas bumbung kelihatan (cut-out di atas bumbung).
	var vis := EquipAuroraRef.pastikan_visual(_pemain) as Node2D
	var cutout := vis.get_node_or_null("CutoutVisual") as Node2D if vis != null else null
	_semak(cutout != null, "Z1: node visual CutoutVisual wujud pada pemain")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(200.0, 120.0)
	_aqua.call("_kemas_kini", 0.05)
	if vis != null:
		vis.call("_kemas_kini_badan")
	var cut_kepala := cutout.get_node_or_null("CutKepala") as Sprite2D if cutout != null else null
	_semak(_pemain.z_index == 51 and cutout != null and cutout.visible
			and cut_kepala != null and cut_kepala.visible
			and cutout.z_index > (bumbung as Sprite2D).z_index,
		"Z2: player ID 0 atas bumbung -> z 51, cut-out visible & z %d > bumbung z 50" % (cutout.z_index if cutout != null else -1))
	# ID 1 dalam: z pulih asal, cut-out bawah bumbung (12), tidak terjejas.
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)
	_aqua.call("_kemas_kini", 0.05)
	if vis != null:
		vis.call("_kemas_kini_badan")
	_semak(_pemain.z_index == 10 and cutout != null and cutout.z_index == 12
			and not (bumbung as Sprite2D).visible,
		"Z3: player ID 1 dalam -> z player 10, cut-out z 12, bumbung tersorok")
	_pemain.reset_lapisan_kawasan()
	_aqua.call("_kemas_kini", 0.05)
	if vis != null:
		vis.call("_kemas_kini_badan")
	_semak(_pemain.z_index == 51 and cutout != null and cutout.z_index > 50,
		"Z4: kembali ke ID 0 atas bumbung -> cut-out naik semula di atas bumbung")

	# 4c) Bug 2: penghalang bumbung menghalang mob luar sahaja.
	var penghalang := _aqua.get_node_or_null("PenghalangBumbung") as StaticBody2D
	_semak(penghalang != null and penghalang.collision_layer == LapisanRef.BIT_PENGHALANG_BUMBUNG
			and penghalang.collision_mask == 0
			and penghalang.is_in_group(LapisanRef.GRUP_PENGHALANG_BUMBUNG),
		"B1: PenghalangBumbung pada layer 11 (1024), mask 0")
	_semak((_pemain.collision_mask & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0
			and (MASK_DALAM & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0,
		"B2: mask pemain ID 0/1 tiada bit penghalang bumbung")
	var luar_masks_ok: bool = true
	for scene_luar in [GALAXY_SCENE, PUTTER_SCENE, PIRANHA_SCENE]:
		var m_luar := scene_luar.instantiate() as CharacterBody2D
		m_luar.set_physics_process(false)
		m_luar.set_process(false)
		add_child(m_luar)
		m_luar.global_position = OFFSET + Vector2(1600.0, 1600.0)
		if (m_luar.collision_mask & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0:
			luar_masks_ok = false
		m_luar.queue_free()
	var husk_luar2 := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_luar2.set_physics_process(false)
	husk_luar2.set_process(false)
	add_child(husk_luar2)
	husk_luar2.global_position = OFFSET + Vector2(-200.0, 200.0)
	if (husk_luar2.collision_mask & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0:
		luar_masks_ok = false
	_semak(luar_masks_ok,
		"B3: mob luar (Husk, GalaxyFish, PutterFish, Piranha) ada bit layer penghalang bumbung")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var halang_bumbung := husk_luar2.move_and_collide(Vector2(80.0, 0.0), true)
	_semak(halang_bumbung != null and halang_bumbung.get_collider() == penghalang,
		"B4: husk luar tidak boleh menembusi dinding/footprint TheAquaHusk ke bawah bumbung")
	# Mob dalam TheAquaHusk (ID 1) tiada bit penghalang dan masih bergerak.
	var husk_dalam := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_dalam.set_physics_process(false)
	husk_dalam.set_process(false)
	_aqua.add_child(husk_dalam)
	husk_dalam.global_position = OFFSET + Vector2(300.0, 400.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(husk_dalam.is_in_group(LapisanRef.GRUP_MOB_AQUA)
			and (husk_dalam.collision_mask & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0
			and (husk_dalam.collision_mask & 32) != 0,
		"B5: mob dalam ID 1 tiada bit penghalang bumbung, layer dinding dalam kekal")
	husk_dalam.global_position = OFFSET + Vector2(300.0, 400.0)
	await get_tree().physics_frame
	var halang_mob_dalam := husk_dalam.move_and_collide(Vector2(40.0, 0.0), true)
	_semak(halang_mob_dalam == null,
		"B6: mob dalam TheAquaHusk (ID 1) masih boleh bergerak dalam kawasan dalam")
	husk_luar2.queue_free()
	husk_dalam.queue_free()
	await _tunggu(40)
	await get_tree().physics_frame
	var b7_luar: bool = JenisMob.bertindih_benda_pejal(get_world_2d(), OFFSET + Vector2(300.0, 400.0), 10.0)
	var b7_dalam: bool = JenisMob.bertindih_benda_pejal(get_world_2d(), OFFSET + Vector2(300.0, 400.0), 10.0,
		LapisanRef.BIT_PENGHALANG_BUMBUNG)
	_semak(b7_luar and not b7_dalam,
		"B7: spawn mob luar ditolak dalam footprint bumbung; spawner husk dalam tidak terjejas")
	await _tunggu(20)

	# 4d) Penutup pejal mulut lorong bawah: tutup celah pintu bawah untuk mob
	# luar tanpa halang pemain ID 0 di bumbung atau akses sah pemain ID 1.
	var penutup_bawah := _aqua.get_node_or_null("PenutupPintuBawah") as StaticBody2D
	var bentuk_penutup_bawah := penutup_bawah.get_node_or_null("Bentuk") as CollisionShape2D if penutup_bawah != null else null
	_semak(penutup_bawah != null and penutup_bawah.collision_layer == (LapisanRef.BIT_PENGHALANG_BUMBUNG | LapisanRef.BIT_KAWASAN[0])
			and penutup_bawah.collision_mask == 0
			and penutup_bawah.is_in_group(LapisanRef.GRUP_PENUTUP_PINTU_BAWAH)
			and bentuk_penutup_bawah != null and bentuk_penutup_bawah.shape is RectangleShape2D
			and (bentuk_penutup_bawah.shape as RectangleShape2D).size == LapisanRef.SAIZ_PENUTUP_PINTU_BAWAH
			and bentuk_penutup_bawah.position == LapisanRef.POSISI_PENUTUP_PINTU_BAWAH,
		"B8: PenutupPintuBawah pejal pada layer 6+11 (1056), group, saiz/posisi mulut lorong bawah")
	# Penutup melitupi seluruh mulut koridor bawah (x 232..304, y 888..928).
	var tutup_penuh: bool = true
	for titik_tutup in [Vector2(232, 895), Vector2(267, 895), Vector2(303, 895),
			Vector2(232, 920), Vector2(267, 920), Vector2(303, 920)]:
		var q_tutup := PhysicsShapeQueryParameters2D.new()
		var b_tutup := CircleShape2D.new()
		b_tutup.radius = 6.0
		q_tutup.shape = b_tutup
		q_tutup.transform = Transform2D(0.0, OFFSET + titik_tutup)
		q_tutup.collision_mask = LapisanRef.BIT_PENGHALANG_BUMBUNG
		q_tutup.collide_with_bodies = true
		q_tutup.collide_with_areas = false
		var kena_tutup := false
		for h in get_world_2d().direct_space_state.intersect_shape(q_tutup, 16):
			if h.get("collider") == penutup_bawah:
				kena_tutup = true
		if not kena_tutup:
			tutup_penuh = false
	_semak(tutup_penuh,
		"B9: penutup pejal melitupi seluruh mulut lorong bawah (x 232..304, y 888..928)")
	# Mob luar tidak boleh masuk ikut celah pintu bawah walaupun penghalang
	# bumbung dilumpuhkan sementara: penutup_bawah sendiri yang menahan.
	var lapisan_penghalang_asal := penghalang.collision_layer
	penghalang.collision_layer = 0
	var husk_pintu := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_pintu.set_physics_process(false)
	husk_pintu.set_process(false)
	add_child(husk_pintu)
	husk_pintu.global_position = OFFSET + Vector2(600.0, 960.0)
	await get_tree().physics_frame
	husk_pintu.global_position = OFFSET + Vector2(267.0, 960.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var halang_pintu := husk_pintu.move_and_collide(Vector2(0.0, -80.0), true)
	_semak(halang_pintu != null and halang_pintu.get_collider() == penutup_bawah,
		"B10: mob luar ditahan penutup pejal bila cuba masuk ikut celah pintu bawah")
	penghalang.collision_layer = lapisan_penghalang_asal
	husk_pintu.queue_free()
	await _tunggu(30)

	# Pemain ID 0 (mask 154) dan ID 1 (mask 186) tidak memeriksa layer penutup.
	_semak((MASK_LUAR & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0
			and (MASK_DALAM & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0,
		"B11: mask pemain 154/186 tiada bit penutup pejal")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(267.0, 850.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var turun_bumbung := _pemain.move_and_collide(Vector2(0.0, 110.0), true)
	_semak(turun_bumbung == null,
		"B12: pemain ID 0 boleh melintas mulut lorong bawah atas bumbung (tiada block penutup)")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(267.0, 960.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var naik_pintu := _pemain.move_and_collide(Vector2(0.0, -110.0), true)
	_semak(naik_pintu != null and naik_pintu.get_collider() == penutup_bawah,
		"B13a: pemain ID 1 ditahan penutup pejal bila cuba masuk ikut celah pintu bawah")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(267.0, 820.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var turun_pintu := _pemain.move_and_collide(Vector2(0.0, 120.0), true)
	_semak(turun_pintu != null and turun_pintu.get_collider() == penutup_bawah,
		"B13b: pemain ID 1 ditahan penutup pejal bila cuba keluar ikut celah pintu bawah")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)

	# Mob dalam TheAquaHusk (ID 1) juga ditahan penutup pejal di mulut pintu.
	var husk_lorong := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_lorong.set_physics_process(false)
	husk_lorong.set_process(false)
	_aqua.add_child(husk_lorong)
	husk_lorong.global_position = OFFSET + Vector2(267.0, 820.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var halang_lorong := husk_lorong.move_and_collide(Vector2(0.0, 70.0), true)
	_semak((husk_lorong.collision_mask & LapisanRef.BIT_PENGHALANG_BUMBUNG) == 0
			and halang_lorong != null and halang_lorong.get_collider() == penutup_bawah,
		"B14: mob dalam (ID 1) tiada bit layer 11 tetapi ditahan layer 6 di mulut pintu bawah")
	husk_lorong.queue_free()
	await _tunggu(30)

	# 5) Tangga bumbung: animasi turun/naik, ID + posisi, tak berulang.
	var tangga_bumbung := _aqua.get_node("TanggaBumbung") as Area2D
	var tangga_bawah := _aqua.get_node("TanggaBawah") as Area2D
	var titik_naik := _aqua.get_node("TitikNaik") as Node2D
	var titik_turun := _aqua.get_node("TitikTurun") as Node2D
	var label_turun := tangga_bumbung.get_node_or_null("Prompt") as Label
	var label_naik := tangga_bawah.get_node_or_null("Prompt") as Label
	_semak(label_turun != null and label_turun.text == "Go down"
			and label_naik != null and label_naik.text == "Go up",
		"T1: teks UI tangga English Go down / Go up")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = tangga_bumbung.global_position
	_pemain.velocity = Vector2.ZERO
	await _tunggu(30)
	_semak(tangga_bumbung.call("dalam_jidar", _pemain.global_position),
		"T2: trigger tangga bumbung mengesan pemain dalam jidar")
	var giliran_awal := int(tangga_bumbung.get("_giliran"))
	tangga_bumbung.call("minta_interaksi", _pemain)
	await get_tree().process_frame
	_semak(bool(_pemain.get_meta("sedang_transisi", false)),
		"T3: transisi tangga kunci input dan tandakan sedang_transisi")
	# Semasa transisi player tak boleh disasarkan/didera mob.
	_pemain.tetapkan_id_lapisan_kawasan(1)
	var husk_target := HUSK_SCENE.instantiate() as CharacterBody2D
	husk_target.add_to_group("MobTheAquaHusk")
	husk_target.set_physics_process(false)
	husk_target.set_process(false)
	add_child(husk_target)
	husk_target.global_position = _pemain.global_position + Vector2(20.0, 0.0)
	_semak(SasaranRef.cari(get_tree(), husk_target) == null,
		"T4: semasa transisi player tidak disasarkan mob")
	hc.set("hp", 10)
	hc.set("is_dead", false)
	hc.call("take_damage", 5)
	_semak(int(hc.get("hp")) == 10,
		"T5: semasa transisi player tidak boleh dicederakan")
	husk_target.queue_free()
	_pemain.tetapkan_id_lapisan_kawasan(0)
	var turun_selesai: bool = await _tunggu_syarat(2500, func():
		return not bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 1)
	_pemain.set_physics_process(false)
	_semak(turun_selesai and int(tangga_bumbung.get("_giliran")) == giliran_awal + 1 \
			and _pemain.global_position.distance_to(titik_turun.global_position) <= 1.0 \
			and _pemain.collision_mask == MASK_DALAM,
		"T6: turun tangga -> ID 1, posisi TitikTurun, mask 186")
	# Tak berulang: panggil semula serta-merta tidak mula transisi baharu.
	tangga_bumbung.call("minta_interaksi", _pemain)
	await get_tree().process_frame
	_semak(int(tangga_bumbung.get("_giliran")) == giliran_awal + 1 \
			and int(_pemain.get("id_lapisan_kawasan")) == 1,
		"T7: permintaan turun berulang diabaikan seketika")
	# Naik semula dari tangga bawah.
	_pemain.global_position = tangga_bawah.global_position
	_pemain.velocity = Vector2.ZERO
	await _tunggu(20)
	var giliran_naik := int(tangga_bawah.get("_giliran"))
	tangga_bawah.call("minta_interaksi", _pemain)
	var naik_selesai: bool = await _tunggu_syarat(2500, func():
		return not bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 0)
	_pemain.set_physics_process(false)
	_semak(naik_selesai and int(tangga_bawah.get("_giliran")) == giliran_naik + 1 \
			and _pemain.global_position.distance_to(titik_naik.global_position) <= 1.0 \
			and _pemain.collision_mask == MASK_LUAR,
		"T8: naik tangga -> ID 0, posisi TitikNaik, mask 154")
	# Pemain berdiri atas trigger tangga bumbung; kunci pendek halang ulang.
	_pemain.global_position = tangga_bumbung.global_position
	_pemain.velocity = Vector2.ZERO
	tangga_bumbung.call("minta_interaksi", _pemain)
	await _tunggu(60)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 \
			and int(tangga_bumbung.get("_giliran")) == giliran_awal + 1,
		"T9: kunci pendek halang tangga berulang bila berdiri atas trigger")

	# 6) Pintu bawah tengah: ditutup sepenuhnya (tiada masuk/keluar).
	var pintu := _aqua.get_node("PintuBawah") as Area2D
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = pintu.global_position
	_pemain.velocity = Vector2(0.0, -30.0)
	pintu.set("_kunci", 0.0)
	pintu.call("_process", 0.016)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 and _pemain.collision_mask == MASK_LUAR,
		"P1: pintu bawah tidak buka akses luar; gerak atas dari luar kekal ID 0")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.velocity = Vector2(0.0, 30.0)
	pintu.set("_kunci", 0.0)
	pintu.call("_process", 0.016)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 1 and _pemain.collision_mask == MASK_DALAM,
		"P2: pintu bawah ditutup; ID 1 gerak bawah dalam trigger kekal ID 1")
	# 6b) Trigger pintu mesti berada di celah bukaan sebenar pintu bawah,
	# bukan di atas kaki dinding/bumbung. Naik dari luar ke bumbung di luar
	# celah pintu kekal ID 0; masuk ikut celah pintu tukar ID 1.
	_semak(pintu.global_position.distance_to(OFFSET + Vector2(267.0, 872.0)) <= 1.0 \
			and bool(pintu.call("dalam_jidar", OFFSET + Vector2(267.0, 872.0))) \
			and not bool(pintu.call("dalam_jidar", OFFSET + Vector2(332.0, 872.0))),
		"P3: trigger pintu di celah bukaan pintu bawah (267,872), bukan (332,872)")
	_semak(not _kena_badan(badan_dinding, OFFSET + Vector2(267.0, 872.0), 32),
		"P4: celah pintu bawah bebas daripada dinding dalam untuk ID 1")
	_pemain.reset_lapisan_kawasan()
	var kekal_luar: bool = true
	for y in [930.0, 910.0, 890.0, 872.0, 850.0, 820.0, 780.0]:
		_pemain.global_position = OFFSET + Vector2(332.0, y)
		_pemain.velocity = Vector2(0.0, -30.0)
		pintu.set("_kunci", 0.0)
		pintu.call("_process", 0.016)
		if int(_pemain.get("id_lapisan_kawasan")) != 0:
			kekal_luar = false
	_semak(kekal_luar,
		"P5: naik dari luar merentas kawasan bekas trigger pintu ke bumbung kekal ID 0")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(267.0, 930.0)
	_pemain.velocity = Vector2(0.0, -30.0)
	pintu.set("_kunci", 0.0)
	pintu.call("_process", 0.016)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0,
		"P6: di luar pintu bawah (y 930) belum tukar ID")
	_pemain.global_position = OFFSET + Vector2(267.0, 886.0)
	_pemain.velocity = Vector2(0.0, -30.0)
	pintu.set("_kunci", 0.0)
	pintu.call("_process", 0.016)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 and _pemain.collision_mask == MASK_LUAR,
		"P7: masuk ikut celah pintu bawah dari luar (gerak atas) kekal ID 0")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(267.0, 870.0)
	_pemain.velocity = Vector2(0.0, -30.0)
	pintu.set("_kunci", 0.0)
	pintu.call("_process", 0.016)
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 1 and _pemain.collision_mask == MASK_DALAM,
		"P8: ID 1 bergerak atas dalam trigger pintu bawah kekal ID 1")

	# 6c) Prompt tangga kelihatan ikut lapisan dan boleh disentuh pada teks.
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = tangga_bumbung.global_position
	_pemain.velocity = Vector2.ZERO
	tangga_bumbung.set("_kunci", 0.0)
	tangga_bumbung.call("_process", 0.016)
	var petua_turun := tangga_bumbung.get_node_or_null("Petua") as Label
	_semak(label_turun.visible and petua_turun != null and petua_turun.visible,
		"T10: prompt Go down + petua F / Tap kelihatan untuk pemain ID 0 di tangga bumbung")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	tangga_bumbung.set("_kunci", 0.0)
	tangga_bumbung.call("_process", 0.016)
	_semak(not label_turun.visible and petua_turun != null and not petua_turun.visible,
		"T11: prompt tangga bumbung tersorok untuk pemain ID 1 (lapisan lain)")
	_pemain.global_position = tangga_bawah.global_position
	tangga_bawah.call("_process", 0.016)
	_semak(label_naik.visible,
		"T12: prompt Go up kelihatan untuk pemain ID 1 di tangga bawah")
	# Tap pada teks prompt "Go down" mesti mula transisi turun.
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = tangga_bumbung.global_position
	_pemain.velocity = Vector2.ZERO
	tangga_bumbung.set("_kunci", 0.0)
	tangga_bumbung.call("_process", 0.016)
	var giliran_tap := int(tangga_bumbung.get("_giliran"))
	var titik_prompt: Vector2 = tangga_bumbung.global_position + Vector2(0.0, -26.0)
	var sentuh := InputEventScreenTouch.new()
	sentuh.index = 0
	sentuh.pressed = true
	sentuh.position = tangga_bumbung.get_canvas_transform() * titik_prompt
	tangga_bumbung.call("_input", sentuh)
	await get_tree().process_frame
	_semak(bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 0,
		"T13: tap pada teks prompt Go down mula transisi turun")
	var tap_selesai: bool = await _tunggu_syarat(2500, func():
		return not bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 1)
	_pemain.set_physics_process(false)
	_semak(tap_selesai and int(tangga_bumbung.get("_giliran")) == giliran_tap + 1,
		"T14: tap prompt selesai -> ID 1 di TitikTurun")
	# T15: turun dari 28 px masuk terus ke mulut trapdoor (bukan 12 px sahaja),
	# hadap bawah semasa animasi dan selepas tiba di TitikTurun.
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = tangga_bumbung.global_position + Vector2(-28.0, 0.0)
	_pemain.velocity = Vector2.ZERO
	tangga_bumbung.set("_kunci", 0.0)
	tangga_bumbung.call("_process", 0.016)
	var spr_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	var kol := _pemain.get_node_or_null("CollisionShape2D") as Node2D
	tangga_bumbung.call("minta_interaksi", _pemain)
	await get_tree().create_timer(0.10).timeout
	var dekat_mulut_t15: bool = _pemain.global_position.distance_to(tangga_bumbung.global_position) < 8.0
	var hadap_t15: bool = spr_base != null and absf(angle_difference(spr_base.rotation, 0.0)) < 0.01 \
		and kol != null and absf(angle_difference(kol.rotation, 0.0)) < 0.01
	var selesai_t15: bool = await _tunggu_syarat(2500, func():
		return not bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 1)
	_pemain.set_physics_process(false)
	_semak(dekat_mulut_t15 and hadap_t15 and selesai_t15 \
			and _pemain.global_position.distance_to(titik_turun.global_position) <= 1.0 \
			and spr_base != null and absf(angle_difference(spr_base.rotation, 0.0)) < 0.01,
		"T15: turun dari 28 px masuk ke mulut trapdoor, hadap bawah, tiba di TitikTurun hadap bawah")
	# T16: naik dari trigger tepat tidak bergerak menjauhi cage; hadap atas.
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = tangga_bawah.global_position
	_pemain.velocity = Vector2.ZERO
	tangga_bawah.set("_kunci", 0.0)
	tangga_bawah.call("_process", 0.016)
	tangga_bawah.call("minta_interaksi", _pemain)
	await get_tree().create_timer(0.06).timeout
	var dekat_mulut_t16: bool = _pemain.global_position.distance_to(tangga_bawah.global_position) <= 0.5
	var selesai_t16: bool = await _tunggu_syarat(2500, func():
		return not bool(_pemain.get_meta("sedang_transisi", false)) \
			and int(_pemain.get("id_lapisan_kawasan")) == 0)
	_pemain.set_physics_process(false)
	_semak(dekat_mulut_t16 and selesai_t16 \
			and _pemain.global_position.distance_to(titik_naik.global_position) <= 1.0 \
			and spr_base != null and absf(angle_difference(spr_base.rotation, PI)) < 0.01,
		"T16: naik dari trigger tidak bergerak menjauhi cage, hadap atas, tiba di TitikNaik")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)

	# 6d) Tangga baharu di sebelah kanan platform pintu masuk bawah, rapat
	# dinding kanan; visual ikut lapisan; cahaya lembut di mulut tangga bawah.
	var pos_tangga := OFFSET + Vector2(327.0, 846.0)
	_semak(tangga_bumbung.global_position.distance_to(pos_tangga) <= 1.0 \
			and tangga_bawah.global_position.distance_to(pos_tangga) <= 1.0 \
			and titik_naik.global_position.distance_to(pos_tangga) <= 1.0 \
			and titik_turun.global_position.distance_to(pos_tangga) <= 1.0,
		"N1: TanggaBumbung, TanggaBawah, TitikNaik dan TitikTurun tepat di (327,846)")
	var bentuk_bumbung := tangga_bumbung.get_node_or_null("Bentuk") as CollisionShape2D
	var bentuk_bawah := tangga_bawah.get_node_or_null("Bentuk") as CollisionShape2D
	_semak(bool(_aqua.call("di_atas_bumbung", tangga_bumbung.global_position)) \
			and bentuk_bumbung != null and bentuk_bumbung.shape is RectangleShape2D \
			and (bentuk_bumbung.shape as RectangleShape2D).size == Vector2(44, 44) \
			and bentuk_bawah != null and bentuk_bawah.shape is RectangleShape2D \
			and (bentuk_bawah.shape as RectangleShape2D).size == Vector2(44, 44) \
			and not _kena_badan(badan_dinding, tangga_bawah.global_position, 32) \
			and _kena_badan(badan_dinding, OFFSET + Vector2(338.0, 846.0), 32) \
			and badan_dinding != null and badan_dinding.collision_layer == 32,
		"N2: trigger tangga kekal 44x44, mulut trapdoor bebas dan dinding dalam kekal layer 6 (32)")
	_semak(not bool(pintu.call("dalam_jidar", titik_naik.global_position)) \
			and not bool(pintu.call("dalam_jidar", titik_turun.global_position)) \
			and not _kena_badan(badan_dinding, titik_turun.global_position, 32) \
			and bool(_aqua.call("di_atas_bumbung", titik_naik.global_position)) \
			and bool(_aqua.call("di_atas_bumbung", titik_turun.global_position)),
		"N3: TitikNaik/TitikTurun bebas, di luar trigger pintu dan dalam kawasan bumbung")
	var sprite_turun := tangga_bumbung.get_node_or_null("SpriteTangga") as Sprite2D
	var sprite_naik := tangga_bawah.get_node("SpriteTangga") as Sprite2D
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = tangga_bumbung.global_position
	tangga_bumbung.call("_process", 0.016)
	tangga_bawah.call("_process", 0.016)
	var ada_sprite_turun: bool = false
	for anak_tangga in tangga_bumbung.get_children():
		if anak_tangga is Sprite2D:
			ada_sprite_turun = true
	_semak(sprite_turun == null and not ada_sprite_turun and not sprite_naik.visible \
			and sprite_naik.z_index == 5,
		"N4: ID 0 di bumbung -> trapdoor dibakar dalam roof, tiada sprite runtime; cage bawah tersorok")
	var bumbung_roof := _aqua.get_node_or_null("Bumbung") as Sprite2D
	var tex_roof: Texture2D = bumbung_roof.texture if bumbung_roof != null else null
	var saiz_roof: Vector2 = Vector2(tex_roof.get_width(), tex_roof.get_height()) if tex_roof != null else Vector2.ZERO
	var piksel_trap: Vector2 = tangga_bumbung.position - bumbung_roof.position if bumbung_roof != null else Vector2.INF
	var hash_roof: String = FileAccess.get_sha256("res://scene/Area/TheAquaHusk/roof_q80.webp")
	_semak(tex_roof != null and tex_roof.resource_path.ends_with("roof_q80.webp") \
			and saiz_roof.distance_to(Vector2(810.0, 1440.0)) <= 0.01 \
			and bumbung_roof != null and not bumbung_roof.centered \
			and bumbung_roof.position.distance_to(Vector2(-128.0, -512.0)) <= 0.01 \
			and piksel_trap.distance_to(Vector2(455.0, 1358.0)) <= 0.01 \
			and hash_roof == "c75366aab212cf978fea25da2439b8a218a234f606bf1bbd5daa5953e3353fd1",
		"N4b: trapdoor dibakar 20x20 di piksel roof (455,1358) = dunia (327,846), hash sepadan, tiada sprite runtime")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	tangga_bumbung.call("_process", 0.016)
	tangga_bawah.call("_process", 0.016)
	_semak(sprite_naik.visible,
		"N5: ID 1 di lantai bawah -> tangga cage lantai bawah kelihatan (z 5 atas lantai, bawah pemain)")
	var tex_cage: Texture2D = sprite_naik.texture
	var saiz_cage_papar: Vector2 = Vector2(tex_cage.get_width(), tex_cage.get_height()) * sprite_naik.scale \
		if tex_cage != null else Vector2.ZERO
	var ada_sprite_cage_lain: bool = false
	for anak_cage in tangga_bawah.get_children():
		if anak_cage is Sprite2D and anak_cage != sprite_naik:
			ada_sprite_cage_lain = true
	var pusat_cage_x: float = tangga_bawah.position.x + sprite_naik.position.x
	var tepi_bracket_x: float = pusat_cage_x + saiz_cage_papar.x * (495.0 / 512.0 - 0.5)
	_semak(tex_cage != null and tex_cage.resource_path.ends_with("tangga_cage_bawah.webp") \
			and saiz_cage_papar.x >= 15.0 and saiz_cage_papar.x <= 17.0 \
			and saiz_cage_papar.y >= 15.0 and saiz_cage_papar.y <= 17.0 \
			and absf(saiz_cage_papar.x - saiz_cage_papar.y) <= 0.01 \
			and absf(tepi_bracket_x - 321.25) <= 2.0 and not ada_sprite_cage_lain,
		"N5b: tangga_cage_bawah.webp %.1fx%.1fpx (nisbah aset), bracket rapat dinding kanan (x~%.1f), tiada sprite lama" \
			% [saiz_cage_papar.x, saiz_cage_papar.y, tepi_bracket_x])
	var mat_cage := sprite_naik.material as ShaderMaterial
	var kod_shader := ""
	if mat_cage != null and mat_cage.shader != null:
		kod_shader = mat_cage.shader.code
	_semak(sprite_turun == null and mat_cage != null \
			and kod_shader.contains("hint_screen_texture") and kod_shader.contains("SCREEN_UV") \
			and kod_shader.contains("multiply") and kod_shader.contains("overlay") \
			and kod_shader.contains("alpha_feather") and kod_shader.contains("shadow_radius_texel") \
			and float(mat_cage.get_shader_parameter("bayang_ao")) > 0.0 \
			and float(mat_cage.get_shader_parameter("multiply_strength")) > 0.0 \
			and float(mat_cage.get_shader_parameter("alpha_feather_max")) > float(mat_cage.get_shader_parameter("alpha_feather_min")),
		"N5c: cage bawah kekal guna shader blend sedia ada; trapdoor tiada sprite runtime")
	_aqua.call("_kemas_kini", 0.05)
	var cahaya = _aqua.get("lampu_tangga")
	var cahaya_ok: bool = cahaya != null and is_instance_valid(cahaya) and cahaya is PointLight2D
	if cahaya_ok:
		var c := cahaya as PointLight2D
		var jejari: float = 64.0 * c.texture_scale
		_semak(c.visible and c.energy <= 0.6 and jejari <= 120.0 \
				and c.global_position.distance_to(tangga_bawah.global_position) <= 24.0,
			"N6: cahaya lembut sekitar mulut tangga bawah aktif bila ID 1 (radius kecil)")
	else:
		_semak(false, "N6: nod cahaya lembut sekitar mulut tangga bawah wujud")
	_pemain.reset_lapisan_kawasan()
	_aqua.call("_kemas_kini", 0.05)
	_semak(cahaya_ok and not (cahaya as PointLight2D).visible,
		"N7: cahaya tangga padam bila ID 0 di bumbung")
	# Jalan dari luar ke bumbung di kawasan tangga/pintu kekal ID 0.
	_pemain.reset_lapisan_kawasan()
	var kekal_bumbung: bool = true
	for y in [930.0, 905.0, 885.0, 860.0, 838.0, 810.0, 780.0]:
		_pemain.global_position = OFFSET + Vector2(306.0, y)
		_pemain.velocity = Vector2(0.0, -30.0)
		pintu.set("_kunci", 0.0)
		pintu.call("_process", 0.016)
		tangga_bumbung.call("_process", 0.016)
		if int(_pemain.get("id_lapisan_kawasan")) != 0:
			kekal_bumbung = false
	_semak(kekal_bumbung,
		"N8: jalan dari luar ke bumbung di kawasan tangga kekal ID 0 (perlu F/tap untuk turun)")
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)

	# 7) Reset bila respawn/pulih.
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.call("letak_pada_posisi_pulih", OFFSET + Vector2(300.0, 400.0))
	_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 and _pemain.collision_mask == MASK_LUAR,
		"R1: letak_pada_posisi_pulih (respawn/teleport) reset ID 0 + mask 154")
	_pemain.tetapkan_id_lapisan_kawasan(1)
	var respawn := _pemain.get_node_or_null("RespawnComponent")
	if respawn != null:
		var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
		respawn.call("execute_player_respawn", hc, spr)
		_semak(int(_pemain.get("id_lapisan_kawasan")) == 0 and _pemain.collision_mask == MASK_LUAR,
			"R2: execute_player_respawn reset ID 0 + mask 154")
		var kanvas_mati = respawn.get("_canvas_layer")
		if kanvas_mati != null and is_instance_valid(kanvas_mati):
			kanvas_mati.queue_free()
		respawn.queue_free()
		await _tunggu(30)

	# 7b) Semua entiti dinamik ikut resolver z lapisan yang sama.
	var bumbung_z := _aqua.get_node("Bumbung") as Sprite2D
	var pos_roof := OFFSET + Vector2(200.0, 120.0)
	var pos_dalam := OFFSET + Vector2(300.0, 400.0)
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = pos_roof
	_aqua.call("_kemas_kini", 0.05)
	var pos_dalam_ok: bool = bool(_aqua.call("di_atas_bumbung", pos_roof)) \
		and bool(_aqua.call("di_atas_bumbung", pos_dalam))
	_semak(pos_dalam_ok, "Z5: kedua-dua titik ujian berada dalam footprint bumbung")

	# Loot/beg atas bumbung (ID 0) dan dalam bilik bawah (ID 1).
	var beg_atas = BEG_SCRIPT.spawn(self, pos_roof,
		[{"id": "item_0001", "nama": "Biji Besi", "kuantiti": 1}], 600.0, 0)
	var beg_dalam = BEG_SCRIPT.spawn(self, pos_dalam,
		[{"id": "item_0001", "nama": "Biji Besi", "kuantiti": 1}], 600.0, 1)
	_aqua.call("_kemas_kini", 0.05)
	_semak(beg_atas != null and beg_atas.z_index > bumbung_z.z_index,
		"Z6: beg loot atas bumbung ID 0 z %d > bumbung z 50" % (beg_atas.z_index if beg_atas != null else -1))
	_semak(beg_dalam != null and beg_dalam.z_index < bumbung_z.z_index,
		"Z7: beg loot dalam ID 1 z %d < bumbung z 50" % (beg_dalam.z_index if beg_dalam != null else -1))
	# Item jatuh (DropComponent) ikut lapisan pencipta melalui meta yang sama.
	# DropComponent menanda meta lapisan pencipta lalu mendaftar item dalam grup
	# EntitiZAquaHusk + atur_z_pada_posisi; ujian tiru langkah yang sama.
	var item_atas = ITEM_SCENE.instantiate() as Node2D
	item_atas.set_meta("id_lapisan_kawasan", 0)
	item_atas.global_position = pos_roof
	add_child(item_atas)
	LapisanRef.daftar_entiti_z(item_atas, 0)
	LapisanRef.atur_z_pada_posisi(item_atas)
	var item_dalam = ITEM_SCENE.instantiate() as Node2D
	item_dalam.set_meta("id_lapisan_kawasan", 1)
	item_dalam.global_position = pos_dalam
	add_child(item_dalam)
	LapisanRef.daftar_entiti_z(item_dalam, 1)
	LapisanRef.atur_z_pada_posisi(item_dalam)
	_aqua.call("_kemas_kini", 0.05)
	_semak(item_atas.z_index > bumbung_z.z_index,
		"Z8: item jatuh atas bumbung ID 0 z %d > bumbung z 50" % item_atas.z_index)
	_semak(item_dalam.z_index < bumbung_z.z_index,
		"Z9: item jatuh dalam ID 1 z %d < bumbung z 50" % item_dalam.z_index)

	# Peluru player atas bumbung (ID 0) mesti nampak; peluru player dalam (ID 1) di bawah.
	var peluru_atas = DRONE_BULLET.instantiate() as Node2D
	peluru_atas.set_meta("pemain_penembak", _pemain)
	peluru_atas.set_physics_process(false)
	add_child(peluru_atas)
	peluru_atas.global_position = pos_roof
	_aqua.call("_kemas_kini", 0.05)
	_semak(peluru_atas.z_index > bumbung_z.z_index,
		"Z10: peluru player (ID 0) atas bumbung z %d > bumbung z 50" % peluru_atas.z_index)
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = pos_dalam
	var peluru_dalam = DRONE_BULLET.instantiate() as Node2D
	peluru_dalam.set_meta("pemain_penembak", _pemain)
	peluru_dalam.set_physics_process(false)
	add_child(peluru_dalam)
	peluru_dalam.global_position = pos_dalam
	_aqua.call("_kemas_kini", 0.05)
	_semak(peluru_dalam.z_index < bumbung_z.z_index,
		"Z11: peluru player (ID 1) dalam z %d < bumbung z 50" % peluru_dalam.z_index)

	# Lendir mob dalam (ID 1) kekal bawah; lendir raider luar (ID 0) di atas bumbung.
	var lendir_dalam := LENDIR_SCENE.instantiate() as Node2D
	lendir_dalam.set_process(false)
	lendir_dalam.set_physics_process(false)
	add_child(lendir_dalam)
	lendir_dalam.global_position = pos_dalam
	var lendir_luar := LENDIR_SCENE.instantiate() as Node2D
	lendir_luar.set("id_lapisan_penembak", 0)
	lendir_luar.set_process(false)
	lendir_luar.set_physics_process(false)
	add_child(lendir_luar)
	lendir_luar.global_position = pos_roof
	_aqua.call("_kemas_kini", 0.05)
	_semak(lendir_dalam.z_index < bumbung_z.z_index,
		"Z12: lendir mob dalam (ID 1) z %d < bumbung z 50" % lendir_dalam.z_index)
	_semak(lendir_luar.z_index > bumbung_z.z_index,
		"Z13: lendir raider luar (ID 0) atas bumbung z %d > bumbung z 50" % lendir_luar.z_index)

	# Dron ikut lapisan pemain sasaran (target_player).
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = pos_roof
	var dron := DRONE_SCENE.instantiate() as Node2D
	dron.set("target_player", _pemain)
	dron.set_process(false)
	dron.set_physics_process(false)
	add_child(dron)
	dron.global_position = pos_roof
	_aqua.call("_kemas_kini", 0.05)
	_semak(dron.z_index > bumbung_z.z_index,
		"Z14: dron pemain atas bumbung (ID 0) z %d > bumbung z 50" % dron.z_index)
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = pos_dalam
	dron.global_position = pos_dalam
	_aqua.call("_kemas_kini", 0.05)
	_semak(dron.z_index < bumbung_z.z_index,
		"Z15: dron pemain dalam (ID 1) z %d < bumbung z 50" % dron.z_index)

	# Proksi pemain MP / bot (astro2 tanpa group Player) ikut peraturan sama.
	var proksi := ASTRO_SCENE.instantiate() as CharacterBody2D
	proksi.set_meta("local", false)
	add_child(proksi)
	if proksi.is_in_group("Player"):
		proksi.remove_from_group("Player")
	proksi.set_physics_process(false)
	proksi.set("id_lapisan_kawasan", 0)
	proksi.global_position = pos_roof
	var vis_proksi := EquipAuroraRef.pastikan_visual(proksi) as Node2D
	var cut_proksi := vis_proksi.get_node_or_null("CutoutVisual") as Node2D if vis_proksi != null else null
	_aqua.call("_kemas_kini", 0.05)
	if vis_proksi != null:
		vis_proksi.call("_kemas_kini_badan")
	_semak(proksi.z_index > bumbung_z.z_index and cut_proksi != null \
			and cut_proksi.z_index > bumbung_z.z_index,
		"Z16: proksi MP/bot ID 0 atas bumbung z %d, cut-out z %d > bumbung z 50" \
			% [proksi.z_index, cut_proksi.z_index if cut_proksi != null else -1])
	proksi.set("id_lapisan_kawasan", 1)
	proksi.global_position = pos_dalam
	_aqua.call("_kemas_kini", 0.05)
	if vis_proksi != null:
		vis_proksi.call("_kemas_kini_badan")
	_semak(proksi.z_index < bumbung_z.z_index and cut_proksi != null \
			and cut_proksi.z_index < bumbung_z.z_index,
		"Z17: proksi MP/bot ID 1 dalam z %d, cut-out z %d < bumbung z 50" \
			% [proksi.z_index, cut_proksi.z_index if cut_proksi != null else -1])

	# Kesan teleport dalam footprint ikut lapisan; UI/HUD tidak disentuh.
	var kesan_atas = KESAN_TELEPORT.new()
	kesan_atas.set_process(false)
	add_child(kesan_atas)
	kesan_atas.global_position = pos_roof
	var kesan_dalam = KESAN_TELEPORT.new()
	kesan_dalam.set_meta("id_lapisan_kawasan", 1)
	kesan_dalam.set_process(false)
	add_child(kesan_dalam)
	kesan_dalam.global_position = pos_dalam
	_aqua.call("_kemas_kini", 0.05)
	_semak(kesan_atas.z_index > bumbung_z.z_index,
		"Z18: kesan teleport ID 0 atas bumbung z %d > bumbung z 50" % kesan_atas.z_index)
	_semak(kesan_dalam.z_index < bumbung_z.z_index,
		"Z19: kesan teleport ID 1 dalam z %d < bumbung z 50" % kesan_dalam.z_index)

	for n in [beg_atas, beg_dalam, item_atas, item_dalam, peluru_atas, peluru_dalam,
			lendir_dalam, lendir_luar, dron, proksi, kesan_atas, kesan_dalam]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_pemain.reset_lapisan_kawasan()
	_pemain.global_position = pos_roof
	await _tunggu(40)

	# 7c) MP: tembakan pemain ID 1 ke husk dalam TheAquaHusk (cermin klien ikut
	# lapisan server, gun_shot dihantar/diterima, suluhan gelap dan damage).
	await _uji_mp_tembakan_husk_dalam()
	# 8) Server MP sahkan permintaan tukar lapisan di trigger sahaja.
	await _uji_server()
	if is_instance_valid(_aqua):
		_aqua.queue_free()
	_pemain.queue_free()
	await _tunggu(80)
	print("HASIL_LAPISAN_KAWASAN=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)



## MP klien + server: husk sebenar dalam TheAquaHusk dihantar dengan lapisan 1;
## cermin mob klien mesti ikut lapisan 1 supaya auto-aim/tembakan pemain ID 1
## tidak ditolak, gun_shot dihantar dan server kenakan damage.
func _uji_mp_tembakan_husk_dalam() -> void:
	var husk := HUSK_SCENE.instantiate() as CharacterBody2D
	husk.set_physics_process(false)
	husk.set_process(false)
	_aqua.add_child(husk)
	husk.global_position = OFFSET + Vector2(300.0, 465.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	husk.set("hp", 10)
	husk.set("max_hp", 10)
	var hc := husk.get_node_or_null("HealthComponent")
	if hc != null:
		if "hp" in hc:
			hc.set("hp", 10)
		if "max_hp" in hc:
			hc.set("max_hp", 10)
	await _tunggu(30)

	# SP: pistol + Flashlight menembak husk sebenar dalam TheAquaHusk.
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)
	_pemain.rotation = 0.0
	var spr_sp := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr_sp != null:
		spr_sp.rotation = 0.0
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	await _tunggu(100)
	_aqua.call("_kemas_kini", 0.05)
	var pistol_sp := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol_sp != null:
		pistol_sp.set_process(false)
	var sasaran_sp = null
	if pistol_sp != null:
		sasaran_sp = GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0, pistol_sp.global_position, [], "left_hand")
	var tembak_sp: bool = false
	if pistol_sp != null and sasaran_sp == husk:
		tembak_sp = bool(pistol_sp.call("_tembak_pistol", _pemain, pistol_sp, husk))
	var kena_sp: bool = await _tunggu_syarat(900, func(): return int(husk.get("hp")) < 10)
	_semak(sasaran_sp == husk and tembak_sp and kena_sp,
		"M0: SP auto-aim + tembakan pistol/lampu beri damage husk dalam TheAquaHusk (HP 10 -> %d)" % int(husk.get("hp")))
	husk.set("hp", 10)
	if hc != null and "hp" in hc:
		hc.set("hp", 10)
	await _tunggu(80)

	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", self)
	await _tunggu(30)
	var senarai: Array = srv.call("_senarai_musuh")
	var id_net := int(husk.get_meta("id_net", 0))
	var data_husk: Dictionary = {}
	for d in senarai:
		if typeof(d) == TYPE_DICTIONARY and int(d.get("id", 0)) == id_net:
			data_husk = d
	_semak(not data_husk.is_empty() and int(data_husk.get("lapisan", -1)) == 1,
		"M1: snapshot server bawa lapisan 1 untuk husk dalam TheAquaHusk")

	var ws := WsPalsu.new()
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.user_id = "1"
	NetworkManager.socket = ws
	_pemain.tetapkan_id_lapisan_kawasan(1)
	_pemain.global_position = OFFSET + Vector2(300.0, 400.0)
	_pemain.rotation = 0.0
	var spr := _pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN})
	await _tunggu(100)
	_aqua.call("_kemas_kini", 0.05)
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	if pistol != null:
		pistol.set_process(false)

	# Server husk sebenar tiada dalam pokok klien sebenar; keluarkan sementara
	# daripada group sasaran supaya auto-aim klien hanya melihat cermin mob.
	husk.remove_from_group("enemy")
	husk.remove_from_group("enemies")
	husk.collision_layer = 0
	var penghalang_husk := husk.get_node_or_null("Penghalang") as StaticBody2D
	var lapisan_penghalang_husk: int = penghalang_husk.collision_layer if penghalang_husk != null else 0
	if penghalang_husk != null:
		penghalang_husk.collision_layer = 0
	var mw := Node.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.call("_on_musuh_update", {"type": "musuh", "musuh": [data_husk]})
	mw.call("_proses_spawn_musuh_tertunda")
	await get_tree().process_frame
	await get_tree().process_frame
	var mirror = (mw.get("_musuh") as Dictionary).get(str(id_net), null)
	_semak(mirror != null and LapisanRef.id_dari_nod(mirror) == 1,
		"M2: cermin husk MP dalam TheAquaHusk dapat ID lapisan 1")
	var disuluh: bool = mirror != null \
			and bool(SuluhanRef.tembakan_boleh_mengenai(_pemain, mirror, "left_hand"))
	var sasaran = null
	if pistol != null:
		sasaran = GunAutoFireRef.cari_sasaran(_pemain, 150.0, 90.0, pistol.global_position, [], "left_hand")
	_semak(disuluh and sasaran == mirror,
		"M3: auto-aim klien MP dapat husk dalam TheAquaHusk dalam suluhan lampu (ID 1)")
	var ditembak: bool = false
	if pistol != null and mirror != null:
		ditembak = bool(pistol.call("_tembak_pistol", _pemain, pistol, mirror))
	_semak(ditembak and mirror != null and int(mirror.get_meta("id_server", 0)) == id_net,
		"M4: klik tembak klien MP lulus semakan lapisan/lampu dan hantar gun_shot husk ID 1")
	var mesej_gun: Dictionary = {
		"type": "gun_shot", "id_musuh": id_net,
		"dx": pistol.global_position.x if pistol != null else _pemain.global_position.x,
		"dy": pistol.global_position.y if pistol != null else _pemain.global_position.y,
		"tangan": "left_hand",
	}

	var email := "tembak.aqua@shootingstar.test"
	var ws_srv := WsPalsu.new()
	var klien := {
		"email": email, "nama": "Uji", "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws_srv,
		"pos": _pemain.global_position, "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"id_lapisan_kawasan": 1,
		"tool_weapon": {"right_hand": ID_FLASHLIGHT, "left_hand": ID_GUN},
		"tool_weapon_dura": {"right_hand": 100, "left_hand": 100},
		"tool_weapon_upgrade": {}, "tool_weapon_uid": {}, "equip_rev": 0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	husk.add_to_group("enemy")
	husk.add_to_group("enemies")
	husk.collision_layer = 128
	if penghalang_husk != null and is_instance_valid(penghalang_husk):
		penghalang_husk.collision_layer = lapisan_penghalang_husk
	ws_srv.mesej.clear()
	srv.set("_drone_peluru", [])
	srv.call("_gun_shot", 1, mesej_gun)
	var ada_shot := false
	for m in ws_srv.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "gun_shot":
			ada_shot = true
	_semak(ada_shot and not (srv.get("_drone_peluru") as Array).is_empty(),
		"M5: server terima gun_shot husk dalam TheAquaHusk (ID lapisan sama, lampu sah)")
	var hp_awal := int(husk.get("hp"))
	for i in 60:
		srv.call("_tick_drone_peluru", 0.02)
		if int(husk.get("hp")) < hp_awal:
			break
	_semak(ada_shot and int(husk.get("hp")) < hp_awal,
		"M6: peluru server kenakan damage pada husk dalam TheAquaHusk (HP %d -> %d)" \
			% [hp_awal, int(husk.get("hp"))])

	var bekas = mirror.get_parent() if mirror != null and is_instance_valid(mirror) else null
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.socket = null
	_pemain.reset_lapisan_kawasan()
	if bekas != null and is_instance_valid(bekas):
		bekas.queue_free()
	mw.queue_free()
	srv.queue_free()
	husk.queue_free()
	await _tunggu(60)


func _uji_server() -> void:
	var email := "lapisan.aqua@shootingstar.test"
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiLapisan"
	add_child(dunia)
	# Pindahkan TheAquaHusk ke dunia ujian server supaya trigger berada
	# dalam pokok dunia tersebut.
	var pos_asal := _aqua.position
	_aqua.reparent(dunia)
	_aqua.position = pos_asal
	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws := WsPalsu.new()
	var klien := {
		"email": email, "nama": "Uji", "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"pos": Vector2.ZERO, "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"id_lapisan_kawasan": 0,
		"tool_weapon": {"left_hand": ID_FLASHLIGHT, "right_hand": ID_GUN},
		"tool_weapon_dura": {}, "tool_weapon_uid": {}, "equip_rev": 0,
		"konsol_id": 0, "konsol_masa": 0.0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	var tb := _aqua.get_node("TanggaBumbung") as Node2D
	var tn := _aqua.get_node("TitikTurun") as Node2D
	var tangga_bawah := _aqua.get_node("TanggaBawah") as Node2D
	var tik_naik := _aqua.get_node("TitikNaik") as Node2D
	# Klien jauh dari trigger: ditolak.
	klien["pos"] = Vector2(99999.0, 99999.0)
	klien["id_lapisan_kawasan"] = 0
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "turun"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 0 and klien["pos"] == Vector2(99999.0, 99999.0),
		"S1: server tolak turun lapisan bila klien bukan di trigger")
	# Klien di trigger tangga bumbung: diterima + pos TitikTurun.
	klien["pos"] = tb.global_position
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "turun"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 1 \
			and (klien["pos"] as Vector2).distance_to(tn.global_position) <= 1.0 \
			and absf(angle_difference(float(klien.get("rot_visual", -1.0)), 0.0)) < 0.01,
		"S2: server terima turun bila klien di trigger; ID 1 + pos TitikTurun + hadap bawah")
	# Aksi sama kali kedua ditolak (tiada tukar berulang).
	klien["pos"] = tb.global_position
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "turun"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 1,
		"S3: server tolak turun berulang (ID tiada bertukar)")
	# Naik di luar trigger ditolak.
	klien["pos"] = Vector2(99999.0, 99999.0)
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "naik"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 1,
		"S4: server tolak naik bila klien bukan di trigger")
	# Naik di trigger tangga bawah: diterima ke ID 0 + TitikNaik.
	klien["pos"] = tangga_bawah.global_position
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "naik"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 0 \
			and (klien["pos"] as Vector2).distance_to(tik_naik.global_position) <= 1.0 \
			and absf(angle_difference(float(klien.get("rot_visual", 0.0)), PI)) < 0.01,
		"S5: server terima naik di trigger; ID 0 + pos TitikNaik + hadap atas")
	# Snapshot world membawa id_lapisan.
	srv.call("_sedut_snapshot")
	var ada_world := false
	var ada_kesan := false
	var kesan_hadap_sah := false
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("type", "")) == "world":
			var ps = m.get("players", {})
			if typeof(ps) == TYPE_DICTIONARY and (ps as Dictionary).has("1"):
				if int(((ps as Dictionary)["1"] as Dictionary).get("id_lapisan", -1)) == 0:
					ada_world = true
		if str(m.get("kesan", "")) == "lapisan_kawasan":
			ada_kesan = true
			if str(m.get("aksi", "")) == "naik" \
					and absf(angle_difference(float(m.get("rot_visual", 0.0)), PI)) < 0.01:
				kesan_hadap_sah = true
	_semak(ada_world and ada_kesan and kesan_hadap_sah,
		"S6: server siar kesan lapisan_kawasan (dengan hadap) dan snapshot id_lapisan")
	# Server guna peraturan lapisan sama untuk sasaran mob/damage.
	var mob_luar := Node2D.new()
	mob_luar.add_to_group("enemy")
	add_child(mob_luar)
	var mob_dalam := Node2D.new()
	mob_dalam.add_to_group("enemy")
	mob_dalam.add_to_group("MobTheAquaHusk")
	add_child(mob_dalam)
	klien["id_lapisan_kawasan"] = 0
	_semak(LapisanRef.server_sama_lapisan(srv, 1, mob_luar) \
			and not LapisanRef.server_sama_lapisan(srv, 1, mob_dalam),
		"S7: server tolak serangan/damage klien ID 0 ke mob dalam ID 1")
	klien["id_lapisan_kawasan"] = 1
	_semak(LapisanRef.server_sama_lapisan(srv, 1, mob_dalam) \
			and not LapisanRef.server_sama_lapisan(srv, 1, mob_luar),
		"S8: server terima klien ID 1 hanya pada mob lapisan sama")
	# Pintu bawah ditutup sepenuhnya: semua aksi pintu bawah ditolak server.
	var pintu := _aqua.get_node("PintuBawah") as Node2D
	klien["id_lapisan_kawasan"] = 0
	klien["pos"] = pintu.global_position
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "masuk_bawah"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 0 \
			and (klien["pos"] as Vector2).distance_to(pintu.global_position) <= 1.0,
		"S9: server tolak masuk_bawah (pintu bawah tiada fungsi masuk)")
	klien["id_lapisan_kawasan"] = 1
	klien["pos"] = pintu.global_position
	srv.call("_lapisan_kawasan_mesej", 1, {"aksi": "keluar_bawah"})
	_semak(int(klien.get("id_lapisan_kawasan")) == 1 \
			and (klien["pos"] as Vector2).distance_to(pintu.global_position) <= 1.0,
		"S10: server tolak keluar_bawah (pintu bawah tiada fungsi keluar)")
	mob_luar.queue_free()
	mob_dalam.queue_free()
	srv.queue_free()
	dunia.queue_free()
	await _tunggu(30)
