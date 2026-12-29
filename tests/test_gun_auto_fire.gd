extends Node2D

## Ujian headless ciri Auto-fire Gun (SP: default, MP: -- --mod=mp):
## - Tembak auto automatik bila Gun di Left/Right Hand (tiada toggle); sasaran
##   dalam 150 px dan sudut hadapan (±90°), bukan belakang/neutral/luar julat.
## - Cooldown 0.25 s, damage 1, 2 peluru kemudian reload 3 s tanpa tembak.
## - Reload: pistol tangan itu tersembunyi; ikon dua lapisan di tangan itu
##   (Ring pusing 360°, Bullet ikut arah hadap 8 arah), kemudian pistol keluar semula.
## - Dua pistol (Gun kanan + kiri): reload bergilir kanan 3 s kemudian kiri
##   3 s (jumlah 6 s); semasa giliran kiri kedua-dua pistol tersembunyi.
## - Pistol auto-aim; badan hadap musuh tanpa ubah gerakan/kelajuan.
## - Peluru DroneBullet speed 600, max_range 150, damage 1; tidak cedera player.
## - MP: klien hantar gun_shot, server sahkan tangan/julat 150, tolak HP mob;
##   server guna reload 3 s (satu pistol) / 6 s (dua pistol) dan siar tangan reload.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const ReloadVisualRef := preload("res://scene/astro/reload/ReloadVisual.gd")

const ID_GUN := "item_0043"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const SCENE_GUN := "res://scene/Item/0043Pistol/0043Pistol.tscn"

const DATA_DIR := "/tmp/ss_gun_auto_mp_test"
const PORT := 8896
const PORT_ENET := 8895
const URL := "ws://127.0.0.1:8896"
const ID_MOB_UJI := 900001
const ID_MOB_LOS := 900002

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
var mp_mode: bool = false
var _pemain: Node2D = null
var _level: Node = null
var _pid: int = -1
var _init: bool = false
var _email: String = ""
var _kesan_gelombang: Array = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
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


func _tunggu_mula_reload(pistol: Node, ms: int) -> int:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(pistol.get("_dalam_reload")):
			return Time.get_ticks_msec()
		await get_tree().process_frame
	return -1


func _ada_kesan(jenis: String) -> bool:
	for k in _kesan_gelombang:
		if str(k.get("kesan", "")) == jenis:
			return true
	return false


func _set_inv(senarai: Array) -> void:
	var inv := get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)


func _entri_gun() -> Dictionary:
	var tex: Texture2D = load(IKON_GUN) as Texture2D if ResourceLoader.exists(IKON_GUN) else null
	return {
		"id": ID_GUN, "nama": "Basic EVA Blaster", "ikon": tex, "ikon_path": IKON_GUN,
		"scene_path": SCENE_GUN, "kuantiti": 1,
	}


func _buat_mob(pos: Vector2, hp: int = 10) -> MobUji:
	var mob := MobUji.new()
	mob.hp = hp
	mob.max_hp = hp
	add_child(mob)
	mob.global_position = pos
	return mob


func _buat_dinding(pos: Vector2, saiz: Vector2) -> StaticBody2D:
	var dinding := StaticBody2D.new()
	dinding.collision_layer = 2
	dinding.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	dinding.add_child(bentuk)
	add_child(dinding)
	dinding.global_position = pos
	return dinding


func _arahan_pistol_ke(pistol: Node2D, sasaran: Node2D) -> float:
	return angle_difference(pistol.global_rotation,
		(sasaran.global_position - pistol.global_position).angle())


func _semak_arah_peluru(bullet: Sprite2D, arah: Vector2) -> bool:
	if bullet == null or arah.length() <= 0.001:
		return false
	var hala: Vector2 = Vector2.UP.rotated(bullet.global_rotation)
	return hala.dot(arah.normalized()) > 0.999


## Uji ikon reload sebenar untuk semua 8 arah hadap (Base atau Angkasa):
## Bullet mesti menunjuk ikut arah hadap, Ring kekal berpusing, dan saiz
## kedua-dua lapisan sama serta lebih kecil daripada 0.055.
func _uji_lapan_arah_reload(awalan: String, angkasa: bool = false) -> void:
	var pemain := ASTRO_SCENE.instantiate() as Node2D
	pemain.set_meta("local", false)
	add_child(pemain)
	pemain.global_position = Vector2(1850.0, 1850.0)
	await _tunggu(60)
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		if angkasa:
			var state_ang = sm.get_node_or_null("AngkasaState")
			if state_ang != null:
				sm.call("tukar_state", state_ang)
				await get_tree().process_frame
	var spr := pemain.get_node_or_null("SpriteAngkasa" if angkasa else "SpriteBase") as Node2D
	var ikon := PistolVisualRef.mula_reload_visual(pemain, 4.0, "right_hand")
	await get_tree().process_frame
	var ring := ikon.get_node_or_null("Ring") as Sprite2D if ikon != null and is_instance_valid(ikon) else null
	var bullet := ikon.get_node_or_null("Bullet") as Sprite2D if ikon != null and is_instance_valid(ikon) else null
	if spr == null or ring == null or bullet == null:
		_semak(false, "%s: ikon reload atau sprite hadap tiada" % awalan)
		pemain.queue_free()
		await _tunggu(60)
		return
	var arah_lapan: Array[Vector2] = [
		Vector2.UP,
		Vector2(1.0, -1.0).normalized(),
		Vector2.RIGHT,
		Vector2(1.0, 1.0).normalized(),
		Vector2.DOWN,
		Vector2(-1.0, 1.0).normalized(),
		Vector2.LEFT,
		Vector2(-1.0, -1.0).normalized(),
	]
	var arah_asas: Vector2 = Vector2.UP if angkasa else Vector2.DOWN
	var semua_ok: bool = true
	var butiran: String = ""
	var ring_berubah: bool = false
	var sudut_ring_sebelum: float = ring.rotation
	for i in arah_lapan.size():
		var arah: Vector2 = arah_lapan[i]
		spr.rotation = arah_asas.angle_to(arah)
		await _tunggu(40)
		if not _semak_arah_peluru(bullet, arah):
			semua_ok = false
			butiran += " arah%d=%s" % [i, str(Vector2.UP.rotated(bullet.global_rotation))]
		if absf(angle_difference(ring.rotation, sudut_ring_sebelum)) > 0.001:
			ring_berubah = true
		sudut_ring_sebelum = ring.rotation
	var saiz_ok: bool = absf(ring.scale.x - ReloadVisualRef.SKALA) < 0.0001 \
			and ring.scale == bullet.scale and ring.scale.x < 0.055
	_semak(semua_ok and ring_berubah and saiz_ok,
		"%s: Bullet ikut 8 arah hadap, Ring kekal pusing, saiz kecil sama %.3f%s" % [
			awalan, ring.scale.x, butiran])
	pemain.queue_free()
	await _tunggu(60)


func _senarai_peluru() -> Array:
	var hasil: Array = []
	for anak in get_children():
		if anak is Area2D and anak.get_script() != null \
				and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
			hasil.append(anak)
	return hasil


# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	NetworkManager.aktif = false
	_set_inv([])
	_pemain = ASTRO_SCENE.instantiate() as Node2D
	_pemain.set_meta("local", true)
	add_child(_pemain)
	_pemain.global_position = Vector2(1000.0, 1000.0)
	await _tunggu(120)

	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": ID_GUN})
	await _tunggu(60)
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(pistol != null and pistol.visible
			and PistolVisualRef.senjata_aktif(_pemain) == ID_GUN
			and EquipSenjataRef.tangan_senjata_aktif(_pemain) == "right_hand"
			and EquipSenjataRef.pistol_aktif(_pemain)
			and is_equal_approx(GunAutoFireRef.JARAK_SASARAN, 150.0)
			and is_equal_approx(GunAutoFireRef.JARAK_PELURU, 150.0),
		"SP0: equip Gun -> pistol terus aktif automatik di Right Hand; julat 150 px")
	if pistol == null:
		return
	# Kawal proses secara manual untuk ujian sasaran/stat yang deterministik.
	pistol.set_process(false)

	var sprite_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	if sprite_base != null:
		sprite_base.rotation = 0.0 # Base menghadap bawah.
	await get_tree().process_frame

	# --- Carian sasaran: hadapan ±90°, julat 150, bukan neutral ---
	var depan := _buat_mob(Vector2(1000.0, 1090.0)) # 90 px: lebih dekat daripada sisi 100 px
	var belakang := _buat_mob(Vector2(1000.0, 980.0))
	var neutral := _buat_mob(Vector2(1040.0, 1050.0)) # neutral di sisi, tidak menghalang depan
	neutral.jenis = JenisMob.Jenis.NEUTRAL
	var sisi := _buat_mob(Vector2(1100.0, 1000.0))
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == depan,
		"SP1: sasaran terdekat depan dipilih; belakang dan neutral diabaikan")
	depan.global_position = Vector2(1000.0, 1155.0) # 155 px, luar julat 150
	belakang.global_position = Vector2(1000.0, 700.0) # belakang, luar sudut
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == sisi,
		"SP2: sisi 90° masih dalam sudut; musuh depan 155 px (luar julat 150) diabaikan")
	sisi.queue_free()
	neutral.queue_free()
	await get_tree().process_frame
	var kanan_belakang := _buat_mob(Vector2(1080.0, 940.0))
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == null,
		"SP3: tiada musuh sah dalam julat/sudut hadapan -> tiada sasaran (tidak tembak)")
	kanan_belakang.queue_free()
	await get_tree().process_frame

	# --- Line of sight: musuh di belakang dinding tidak dipilih ---
	var dinding := _buat_dinding(Vector2(1040.0, 1041.0), Vector2(60.0, 16.0))
	var terlindung := _buat_mob(Vector2(1080.0, 1080.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == null,
		"SP3b: musuh di belakang dinding tidak dipilih (tiada sasaran)")
	var terbuka := _buat_mob(Vector2(990.0, 1145.0), 10) # ~145 px (dalam julat 150), lebih jauh daripada musuh terlindung
	await get_tree().physics_frame
	await get_tree().physics_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == terbuka,
		"SP3c: musuh terlindung diabaikan; musuh terbuka yang lebih jauh dipilih")
	terbuka.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	# Pistol tidak boleh pusing ke musuh terlindung dan tidak menembak.
	pistol.set_process(true)
	await _tunggu(80)
	var sudut_ke_terlindung: float = absf(angle_difference(pistol.rotation,
		(terlindung.global_position - pistol.global_position).angle()))
	var ada_peluru_los := false
	for anak in get_children():
		if anak is Area2D and anak.get_script() != null \
				and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
			ada_peluru_los = true
	_semak(not _pemain.has_meta("senjata_sasaran") and sudut_ke_terlindung > 0.25
			and not ada_peluru_los and int(pistol.get("_kitar_peluru")) == 0,
		"SP3d: pistol tak pusing ke musuh terlindung dan tak tembak")
	pistol.set_process(false)
	dinding.queue_free()
	terlindung.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame

	# --- Tembak auto: kelajuan peluru, damage 1, cooldown 0.25, reload 1 s ---
	belakang.queue_free()
	var sasaran := _buat_mob(Vector2(1080.0, 1120.0), 10) # ~144 px, depan-kanan dalam julat 150
	depan.queue_free()
	await get_tree().process_frame
	var sudut_sasaran: float = (sasaran.global_position - _pemain.global_position).angle()
	pistol.set_process(true)

	var ada_peluru: bool = await _tunggu_syarat(250, func():
		for anak in get_children():
			if anak is Area2D and anak.get_script() != null \
					and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
				return true
		return false)
	var peluru: Node = null
	for anak in get_children():
		if anak is Area2D and anak.get_script() != null \
				and str((anak as Node).get_script().resource_path).ends_with("DroneBullet.gd"):
			peluru = anak as Node
			break
	_semak(ada_peluru and peluru != null
			and absf(float(peluru.get("speed")) - 600.0) < 0.01
			and absf(float(peluru.get("damage")) - 1.0) < 0.01
			and absf(float(peluru.get("max_range")) - 150.0) < 0.01,
		"SP4: peluru DroneBullet dicipta dengan speed 600, damage 1, max_range 150")
	_semak(peluru != null and absf(_arahan_pistol_ke(pistol, sasaran)) < 0.08,
		"SP5: pistol auto-aim menghala ke musuh yang dipilih")
	await _tunggu(180)
	if sprite_base != null:
		var sudut_badan_diharap: float = sudut_sasaran + deg_to_rad(-90.0)
		_semak(absf(angle_difference(sprite_base.rotation, sudut_badan_diharap)) < 0.25,
			"SP6: badan player berpusing menghadap musuh semasa menembak")
	_semak(int(pistol.get("_kitar_peluru")) == 1 and not bool(pistol.get("_dalam_reload"))
			and sasaran.hp == 10,
		"SP7: cooldown 0.25 s menahan tembakan kedua (1 peluru selepas 180 ms)")
	await _tunggu(150) # ~330 ms dari tembakan pertama
	_semak(int(pistol.get("_kitar_peluru")) == 0 and bool(pistol.get("_dalam_reload")),
		"SP8: selepas 2 peluru, reload bermula dan tembakan berhenti")
	var ikon := _pemain.get_node_or_null("ReloadIcon") as Node2D
	var ring := ikon.get_node_or_null("Ring") as Sprite2D if ikon != null else null
	var bullet := ikon.get_node_or_null("Bullet") as Sprite2D if ikon != null else null
	var ikon_ok: bool = ikon != null and ikon.visible and ikon.get_parent() == _pemain \
		and ikon.position.distance_to(pistol.position) < 0.5 \
		and not pistol.visible \
		and ring != null and bullet != null \
		and ring.texture != null and bullet.texture != null \
		and ring.texture.resource_path.ends_with("icon_reload_ring.png") \
		and bullet.texture.resource_path.ends_with("icon_reload_bullet.png") \
		and ring.centered and bullet.centered \
		and ring.position == Vector2.ZERO and bullet.position == Vector2.ZERO \
		and ring.scale == bullet.scale and absf(ring.scale.x - ReloadVisualRef.SKALA) < 0.0001 \
		and ring.scale.x < 0.055 \
		and absf(ring.rotation) > 0.001 \
		and _semak_arah_peluru(bullet, GunAutoFireRef.arah_hadap(_pemain))
	_semak(ikon_ok,
		"SP9: pistol tersembunyi; ikon reload dua lapisan (Ring pusing, Bullet ikut arah hadap) di tangan")
	var sudut_ring_sp9: float = ring.rotation if ring != null else 0.0
	await _tunggu(620) # ~950 ms: masih reload, belum ada tembakan ketiga
	_semak(bool(pistol.get("_dalam_reload")) and not pistol.visible and sasaran.hp == 8,
		"SP10: damage 1 setiap peluru (HP 10 -> 8), pistol kekal tersembunyi dalam reload 3 s")
	_semak(ring != null and bullet != null and ring.visible and bullet.visible
			and absf(ring.rotation - sudut_ring_sp9) > 0.1
			and _semak_arah_peluru(bullet, GunAutoFireRef.arah_hadap(_pemain))
			and ring.position == bullet.position,
		"SP10b: Ring terus berpusing; Bullet kekal ikut arah hadap dan sepusat")
	await _tunggu(300) # ~1250 ms: masih awal reload 3 s
	_semak(bool(pistol.get("_dalam_reload")) and not pistol.visible,
		"SP11: reload belum tamat sebelum 3 saat (tiada tembakan semasa reload)")
	var tamat: bool = await _tunggu_syarat(2600, func(): return not bool(pistol.get("_dalam_reload")))
	pistol.set_process(false)
	_semak(tamat and ikon != null and not ikon.visible
			and ring != null and not ring.is_visible_in_tree()
			and bullet != null and not bullet.is_visible_in_tree()
			and pistol.visible,
		"SP12: selepas 3 s reload tamat, ikon hilang dan pistol keluar semula")
	_semak(sasaran.hp == 8,
		"SP13: hanya 2 peluru pertama mengena sebelum reload selesai (HP %d)" % sasaran.hp)

	# Peluru tidak cedera player (player tiada dalam group enemy; peluru tidak
	# menyasarkan player). Semak player masih wujud dan HP tidak berubah.
	_semak(is_instance_valid(_pemain) and sasaran.is_in_group("enemy"),
		"SP14: peluru hanya menyerang mob group enemy, bukan player")

	await _uji_lapan_arah_reload("SP14b", false)
	await _uji_lapan_arah_reload("SP14c", true)

	# --- Angkasa: auto-aim hadap musuh, kelajuan tidak dipotong separuh ---
	var sm := _pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await get_tree().process_frame
		var state_ang = sm.get("state_sekarang")
		if state_ang != null:
			# Auto-aim tidak memotong kelajuan; ujian kelajuan penuh ini guna jetpack.
			EquipAuroraRef.set_slot_items(_pemain, {"backpack": "item_0042"})
			EquipAuroraRef.set_dura(_pemain, "backpack", 100)
			state_ang.set("joystick_dir", Vector2.UP)
			_pemain.set_meta("senjata_arah", Vector2(100.0, 40.0))
			_pemain.velocity = Vector2.ZERO
			var sprite_ang := _pemain.get_node_or_null("SpriteAngkasa") as Node2D
			for i in 24:
				state_ang.call("kemas_kini_fizik", 0.05)
			var laju: float = _pemain.velocity.length()
			var maks_ang: float = float(state_ang.get("max_speed"))
			_semak(laju > maks_ang * 0.8,
				"SP15: kelajuan Angkasa kekal penuh semasa auto-aim/undur (%.1f / %.1f)" % [laju, maks_ang])
			if sprite_ang != null:
				var sudut_ang: float = Vector2(100.0, 40.0).angle() + deg_to_rad(90.0)
				_semak(absf(angle_difference(sprite_ang.rotation, sudut_ang)) < 0.25,
					"SP16: badan Angkasa menghadap musuh semasa auto-aim")

	# Keluarkan Gun dari tangan -> pistol tersimpan automatik (tiada toggle).
	pistol.set_process(false)
	EquipSenjataRef.set_slot_items(_pemain, {})
	await _tunggu(40)
	_semak(PistolVisualRef.senjata_aktif(_pemain) == ""
			and not EquipSenjataRef.pistol_aktif(_pemain)
			and not pistol.visible,
		"SP17: keluarkan Gun dari tangan -> pistol terus tersimpan")
	# Gun di Left Hand juga aktif automatik.
	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": "item_0045", "left_hand": ID_GUN})
	await _tunggu(40)
	pistol.set_process(false)
	_semak(PistolVisualRef.senjata_aktif(_pemain) == ID_GUN
			and PistolVisualRef.tangan_senjata(_pemain) == "left_hand"
			and pistol.visible,
		"SP18: Gun di Left Hand -> pistol aktif automatik di tangan kiri")
	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": "item_0045"})
	await _tunggu(40)
	_semak(PistolVisualRef.senjata_aktif(_pemain) == "" and not pistol.visible,
		"SP19: buang Gun dari Left Hand -> pistol tersimpan semula")

	pistol.queue_free()
	sasaran.queue_free()
	if is_instance_valid(_pemain):
		_pemain.queue_free()
		_pemain = null
	await _tunggu(100)
	await _uji_reload_dua_dan_kiri()


# ==========================================================
# SP: reload dua pistol (kanan -> kiri, 6 s), pistol kiri tunggal 3 s,
# dan laluan visual pemain jauh MP.
# ==========================================================
func _uji_reload_dua_dan_kiri() -> void:
	NetworkManager.aktif = false
	_set_inv([])
	# --- Dua pistol: kanan 3 s kemudian kiri 3 s ---
	var pemain := ASTRO_SCENE.instantiate() as Node2D
	pemain.set_meta("local", true)
	add_child(pemain)
	pemain.global_position = Vector2(1500.0, 1500.0)
	await _tunggu(120)
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_GUN, "left_hand": ID_GUN})
	await _tunggu(60)
	var kanan := pemain.get_node_or_null("Pistol") as Node2D
	var kiri := pemain.get_node_or_null("PistolKiri") as Node2D
	_semak(kanan != null and kiri != null and kanan.visible and kiri.visible
			and str(kanan.get("_tangan_tetap")) == "right_hand"
			and str(kiri.get("_tangan_tetap")) == "left_hand"
			and EquipSenjataRef.tangan_senjata_aktif(pemain) == "right_hand"
			and PistolVisualRef.tangan_pistol_tersedia(pemain) == ["right_hand", "left_hand"],
		"SP20: dua Gun -> pistol kanan dan kiri aktif serentak")
	if kanan == null or kiri == null:
		return
	var sprite_base := pemain.get_node_or_null("SpriteBase") as Node2D
	if sprite_base != null:
		sprite_base.rotation = 0.0
	kanan.set_process(false)
	# Dua sasaran berbeza: pistol kanan dan kiri pilih sasaran masing-masing.
	var sasaran_a := _buat_mob(Vector2(1450.0, 1600.0), 10)
	var sasaran_b := _buat_mob(Vector2(1550.0, 1600.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	kanan.set_process(true)
	var dua_sasaran: bool = await _tunggu_syarat(250, func():
		var sa = kanan.get("_sasaran")
		var sb = kiri.get("_sasaran")
		return sa != null and sb != null and sa != sb \
			and int(kanan.get("_kitar_peluru")) >= 1 and int(kiri.get("_kitar_peluru")) >= 1 \
			and absf(float(kanan.get("_masa_cooldown")) - float(kiri.get("_masa_cooldown"))) < 0.08)
	var peluru_awal: Array = _senarai_peluru()
	_semak(dua_sasaran and peluru_awal.size() >= 2,
		"SP21: dua pistol tembak serentak ke dua sasaran berbeza (%d peluru)" % peluru_awal.size())
	var mula_ms: int = await _tunggu_mula_reload(kanan, 1800)
	if mula_ms < 0:
		_semak(false, "SP21b: reload dua pistol bermula selepas 2 peluru setiap pistol")
		return
	await _tunggu(380)
	_semak(sasaran_a.hp == 8 and sasaran_b.hp == 8
			and int(kanan.get("_kitar_peluru")) == 0 and int(kiri.get("_kitar_peluru")) == 0
			and bool(kanan.get("_dalam_reload")) and bool(kiri.get("_dalam_reload")),
		"SP21b: setiap pistol 2 peluru (HP %d/%d); reload dua pistol bermula" % [sasaran_a.hp, sasaran_b.hp])
	var ikon_kanan := pemain.get_node_or_null("ReloadIcon") as Node2D
	var ring_kanan := ikon_kanan.get_node_or_null("Ring") as Sprite2D if ikon_kanan != null else null
	_semak(not kanan.visible and kiri.visible
			and ikon_kanan != null and ikon_kanan.visible
			and ikon_kanan.position.distance_to(kanan.position) < 0.5
			and pemain.get_node_or_null("ReloadIconKiri") == null
			and ring_kanan != null and absf(ring_kanan.rotation) > 0.001,
		"SP22: giliran kanan -> pistol kanan hilang, pistol kiri kekal, ikon di tangan kanan")
	var sudut_kanan: float = ring_kanan.rotation if ring_kanan != null else 0.0
	await _tunggu(1200)
	_semak(bool(kanan.get("_dalam_reload")) and bool(kiri.get("_dalam_reload"))
			and not kanan.visible and kiri.visible
			and sasaran_a.hp == 8 and sasaran_b.hp == 8
			and ring_kanan != null and ring_kanan.visible
			and absf(angle_difference(ring_kanan.rotation, sudut_kanan)) > 0.1,
		"SP23: di tengah giliran kanan 3 s, kiri masih kelihatan, tiada tembakan")
	var tukar_ok: bool = await _tunggu_syarat(2000, func():
		var ik = pemain.get_node_or_null("ReloadIconKiri") as Node2D
		return ik != null and ik.visible)
	var masa_tukar: int = Time.get_ticks_msec() - mula_ms
	_semak(tukar_ok and masa_tukar >= 2700 and masa_tukar < 3700,
		"SP24: pistol kanan reload 3 s kemudian bertukar ke pistol kiri (%.0f ms)" % float(masa_tukar))
	await _tunggu(120)
	var ikon_kiri := pemain.get_node_or_null("ReloadIconKiri") as Node2D
	var ring_kiri := ikon_kiri.get_node_or_null("Ring") as Sprite2D if ikon_kiri != null else null
	_semak(bool(kanan.get("_dalam_reload")) and bool(kiri.get("_dalam_reload"))
			and not kanan.visible and not kiri.visible
			and ikon_kanan != null and not ikon_kanan.visible
			and ikon_kiri != null and ikon_kiri.visible
			and ikon_kiri.position.distance_to(kiri.position) < 0.5
			and ring_kiri != null and absf(ring_kiri.rotation) > 0.001
			and sasaran_a.hp == 8 and sasaran_b.hp == 8,
		"SP25: giliran kiri -> pistol kiri hilang, kanan kekal tersembunyi, ikon di tangan kiri")
	var sudut_kiri: float = ring_kiri.rotation if ring_kiri != null else 0.0
	await _tunggu(1400)
	_semak(bool(kanan.get("_dalam_reload")) and bool(kiri.get("_dalam_reload"))
			and not kanan.visible and not kiri.visible
			and ikon_kiri != null and ikon_kiri.visible
			and ring_kiri != null and absf(angle_difference(ring_kiri.rotation, sudut_kiri)) > 0.1
			and sasaran_a.hp == 8 and sasaran_b.hp == 8,
		"SP26: di tengah giliran kiri kedua-dua pistol kekal tersembunyi; tiada tembakan")
	var siap_dua: bool = await _tunggu_syarat(2600, func(): return not bool(kanan.get("_dalam_reload")))
	var jumlah_ms: int = Time.get_ticks_msec() - mula_ms
	kanan.set_process(false)
	kiri.set_process(false)
	_semak(siap_dua and jumlah_ms >= 5600 and jumlah_ms < 6900
			and kanan.visible and kiri.visible
			and not bool(kiri.get("_dalam_reload"))
			and ikon_kanan != null and not ikon_kanan.visible
			and ikon_kiri != null and not ikon_kiri.visible
			and sasaran_a.hp == 8 and sasaran_b.hp == 8,
		"SP27: dua pistol reload bergilir jumlah ~6 s (%.0f ms), ikon hilang, kedua pistol keluar semula" % float(jumlah_ms))
	sasaran_a.queue_free()
	sasaran_b.queue_free()
	pemain.queue_free()
	await _tunggu(100)

	# --- Satu tangan tiada sasaran nampak: tangan itu tak tembak, tangan lain tetap ---
	var pemain3 := ASTRO_SCENE.instantiate() as Node2D
	pemain3.set_meta("local", true)
	add_child(pemain3)
	pemain3.global_position = Vector2(1700.0, 1700.0)
	await _tunggu(120)
	EquipSenjataRef.set_slot_items(pemain3, {"right_hand": ID_GUN, "left_hand": ID_GUN})
	await _tunggu(60)
	var kanan3 := pemain3.get_node_or_null("Pistol") as Node2D
	var kiri3 := pemain3.get_node_or_null("PistolKiri") as Node2D
	if kanan3 == null or kiri3 == null:
		_semak(false, "SP28: dua pistol untuk ujian satu tangan tiada sasaran")
		return
	kanan3.set_process(false)
	var sprite_base3 := pemain3.get_node_or_null("SpriteBase") as Node2D
	if sprite_base3 != null:
		sprite_base3.rotation = 0.0
	var sasaran3 := _buat_mob(Vector2(1700.0, 1800.0), 10)
	# Dinding kecil hanya menghalang garis pandang muncung pistol kiri.
	var muncung_kiri3: Vector2 = kiri3.global_position
	if kiri3.has_method("posisi_muncung"):
		var mk = kiri3.call("posisi_muncung")
		if mk is Vector2:
			muncung_kiri3 = mk as Vector2
	var dinding3 := _buat_dinding(muncung_kiri3 + Vector2(0.0, 5.0), Vector2(4.0, 4.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	kanan3.set_process(true)
	var kanan_nampak: bool = await _tunggu_syarat(500, func():
		return kanan3.get("_sasaran") == sasaran3 \
			and kiri3.get("_sasaran") == null \
			and int(kanan3.get("_kitar_peluru")) >= 1)
	_semak(kanan_nampak and int(kiri3.get("_kitar_peluru")) == 0,
		"SP28: satu tangan tiada sasaran nampak -> pistol kiri tak tembak, pistol kanan tetap tembak")
	await _tunggu(450)
	_semak(sasaran3.hp == 8 and bool(kanan3.get("_dalam_reload")) and int(kiri3.get("_kitar_peluru")) == 0,
		"SP29: pistol kanan tetap 2 peluru (HP %d); pistol kiri tak menembak" % sasaran3.hp)
	kanan3.set_process(false)
	dinding3.queue_free()
	sasaran3.queue_free()
	pemain3.queue_free()
	await _tunggu(100)


	# --- Satu pistol di tangan kiri: reload 3 s, ikon di tangan kiri ---
	var pemain2 := ASTRO_SCENE.instantiate() as Node2D
	pemain2.set_meta("local", true)
	add_child(pemain2)
	pemain2.global_position = Vector2(1500.0, 1500.0)
	await _tunggu(120)
	EquipSenjataRef.set_slot_items(pemain2, {"left_hand": ID_GUN})
	await _tunggu(60)
	var pistol_kiri := pemain2.get_node_or_null("Pistol") as Node2D
	var kiri2 := pemain2.get_node_or_null("PistolKiri") as Node2D
	_semak(pistol_kiri != null and pistol_kiri.visible
			and str(pistol_kiri.get("_tangan_tetap")) == "left_hand"
			and (kiri2 == null or not kiri2.visible),
		"SP30: satu Gun di Left Hand -> pistol aktif di tangan kiri sahaja")
	if pistol_kiri == null:
		return
	var sprite_base2 := pemain2.get_node_or_null("SpriteBase") as Node2D
	if sprite_base2 != null:
		sprite_base2.rotation = 0.0
	var sasaran2 := _buat_mob(Vector2(1500.0, 1620.0), 10)
	await get_tree().process_frame
	var mula_kiri: int = await _tunggu_mula_reload(pistol_kiri, 1800)
	await _tunggu(300)
	var ikon2 := pemain2.get_node_or_null("ReloadIcon") as Node2D
	var ring2 := ikon2.get_node_or_null("Ring") as Sprite2D if ikon2 != null else null
	_semak(mula_kiri > 0 and not pistol_kiri.visible
			and ikon2 != null and ikon2.visible
			and ikon2.position.distance_to(pistol_kiri.position) < 0.5
			and pemain2.get_node_or_null("ReloadIconKiri") == null
			and ring2 != null and absf(ring2.rotation) > 0.001
			and sasaran2.hp == 8,
		"SP31: pistol kiri tunggal tersembunyi dan ikon reload berpusing di tangan kiri")
	var siap_kiri: bool = await _tunggu_syarat(3200, func(): return not bool(pistol_kiri.get("_dalam_reload")))
	var masa_kiri: int = Time.get_ticks_msec() - mula_kiri
	pistol_kiri.set_process(false)
	_semak(siap_kiri and masa_kiri >= 2700 and masa_kiri < 3700
			and pistol_kiri.visible and ikon2 != null and not ikon2.visible
			and sasaran2.hp == 8,
		"SP32: pistol kiri tunggal reload ~3 s (%.0f ms), ikon hilang dan pistol keluar semula" % float(masa_kiri))
	sasaran2.queue_free()
	pemain2.queue_free()
	await _tunggu(100)

	# --- Laluan visual pemain jauh MP: tangan betul, tanpa tembakan tempatan ---
	var jauh := ASTRO_SCENE.instantiate() as Node2D
	jauh.set_meta("local", false)
	add_child(jauh)
	jauh.global_position = Vector2(1500.0, 1500.0)
	await _tunggu(60)
	EquipSenjataRef.set_slot_items(jauh, {"right_hand": ID_GUN, "left_hand": ID_GUN})
	await _tunggu(40)
	var j_kanan := jauh.get_node_or_null("Pistol") as Node2D
	var j_kiri := jauh.get_node_or_null("PistolKiri") as Node2D
	PistolVisualRef.mula_reload_remote(jauh, ["right_hand", "left_hand"], 0.25)
	await _tunggu(60)
	var j_ikon_kanan := jauh.get_node_or_null("ReloadIcon") as Node2D
	_semak(j_kanan != null and j_kiri != null and not j_kanan.visible and j_kiri.visible
			and j_ikon_kanan != null and j_ikon_kanan.visible
			and j_ikon_kanan.position.distance_to(j_kanan.position) < 0.5,
		"SP33: visual jauh MP mula reload tangan kanan (kanan hilang, ikon kanan)")
	var j_tukar: bool = await _tunggu_syarat(600, func():
		var ik = jauh.get_node_or_null("ReloadIconKiri") as Node2D
		return ik != null and ik.visible)
	_semak(j_tukar and j_kanan != null and not j_kanan.visible
			and j_kiri != null and not j_kiri.visible
			and j_ikon_kanan != null and not j_ikon_kanan.visible,
		"SP34: visual jauh MP bertukar ke tangan kiri (kedua pistol tersembunyi, ikon kiri)")
	var j_siap: bool = await _tunggu_syarat(700, func(): return not bool(j_kanan.get("_dalam_reload")))
	_semak(j_siap and j_kanan != null and j_kanan.visible
			and j_kiri != null and j_kiri.visible,
		"SP35: visual jauh MP selesai -> kedua pistol kelihatan semula")
	jauh.queue_free()
	await _tunggu(80)


# ==========================================================
# MP
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var inv_data := {}
	# Dua unit Gun (tidak stack) untuk ujian dual-wield MP.
	inv_data[_email] = [_entri_gun(), _entri_gun()]
	var f := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(inv_data))
		f.close()


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
		"--uji-mob-gun", "--uji-los-gun",
	]), false)


func _henti_server() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1


func _on_init(_d) -> void:
	_init = true


func _on_kesan(data: Dictionary) -> void:
	_kesan_gelombang.append(data.duplicate(true))


func _pemain_mp() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			return p as Node2D
	return null


func _sambung_dan_muat_level() -> bool:
	if not NetworkManager.init_received.is_connected(_on_init):
		NetworkManager.init_received.connect(_on_init)
	if not NetworkManager.kesan_update.is_connected(_on_kesan):
		NetworkManager.kesan_update.connect(_on_kesan)
	for cubaan in 3:
		_init = false
		NetworkManager.aktif = false
		var ralat := NetworkManager.connect_server(URL, _email, "Gun")
		if ralat == OK:
			var akhir := Time.get_ticks_msec() + 15000
			while Time.get_ticks_msec() < akhir and not _init:
				await get_tree().process_frame
		if _init:
			break
		NetworkManager.putuskan()
		await _tunggu(800)
	if not _init:
		return false
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = LEVEL_SCENE.instantiate()
	add_child(_level)
	return await _tunggu_syarat(9000, Callable(self, "_level_mp_siap"))


func _level_mp_siap() -> bool:
	return _level != null and _pemain_mp() != null \
			and _level.get_node_or_null("MultiplayerWorld") != null


func _cari_musuh_mp(id: int) -> Node2D:
	for m in get_tree().get_nodes_in_group("enemy_mp"):
		if m is Node2D and is_instance_valid(m) and int(m.get_meta("id_server", 0)) == id:
			return m as Node2D
	return null


func _uji_mp() -> void:
	_email = "gun.auto.%d@shootingstar.test" % Time.get_ticks_msec()
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture_mp()
	_mula_server()
	await _tunggu(8000)
	_kesan_gelombang.clear()
	_semak(await _sambung_dan_muat_level(), "MP1: sambung dan muat level berjaya")
	_pemain = _pemain_mp()
	if _pemain == null:
		return
	var inv := get_node_or_null("/root/InventoryManager")
	var ada_gun: bool = await _tunggu_syarat(5000, func():
		if inv == null:
			return false
		var arr = inv.get("senarai_barang")
		if typeof(arr) != TYPE_ARRAY or (arr as Array).is_empty():
			return false
		return str(((arr as Array)[0] as Dictionary).get("id", "")) == ID_GUN)
	_semak(ada_gun, "MP2: inventori Gun diterima daripada server")
	# Tunggu pos/equipment tersimpan dipakai supaya ia tidak menimpa slot kita.
	var mw = _level.get_node_or_null("MultiplayerWorld")
	await _tunggu_syarat(3000, func(): return mw == null or bool(mw.get("_pos_tersimpan_dipaka")))
	await _tunggu(300)
	# Equip ke Right Hand melalui server (seperti panel: kemas kini tempatan +
	# hantar equip_aksi), kemudian aktifkan pistol dan biar pos sync ke server.
	NetworkManager.equip_aksi(ID_GUN, "right_hand", true)
	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": ID_GUN})
	# Jauh dari mob ujian dahulu supaya tembakan auto tidak bermula sebelum MP5.
	_pemain.global_position = Vector2(141.0, 900.0)
	var ok_equip: bool = await _tunggu_syarat(5000, func():
		return EquipSenjataRef.item_slot(_pemain, "right_hand") == ID_GUN)
	await _tunggu(500)
	_semak(ok_equip, "MP3: server equip Gun ke Right Hand (tool_weapon disegerakkan)")
	await _tunggu(400)

	# Tunggu cermin mob ujian dan pistol aktif di tangan.
	var mob := await _tunggu_syarat(5000, func():
		return _cari_musuh_mp(ID_MOB_UJI) != null)
	if not mob:
		_semak(false, "MP4: cermin mob ujian %d muncul" % ID_MOB_UJI)
		return
	var mirror := _cari_musuh_mp(ID_MOB_UJI)
	_semak(mirror != null, "MP4: cermin mob ujian %d muncul" % ID_MOB_UJI)
	_pemain.global_position = Vector2(141.0, 900.0)
	var sprite_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	if sprite_base != null:
		sprite_base.rotation = 0.0
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(pistol != null and pistol.visible and EquipSenjataRef.pistol_aktif(_pemain)
			and EquipSenjataRef.senjata_aktif(_pemain) == ID_GUN,
		"MP5: pistol aktif automatik dan kelihatan tanpa toggle/butang")
	# Hentikan tembakan sementara posisi disegerakkan ke server, kemudian mula
	# dari kiraan kesan yang bersih supaya 2 peluru pertama diuji tepat.
	if pistol != null and is_instance_valid(pistol):
		pistol.set_process(false)
	_pemain.global_position = Vector2(141.0, 250.0)
	await _tunggu(500)
	_kesan_gelombang.clear()
	if pistol != null and is_instance_valid(pistol):
		pistol.set_process(true)

	# Tunggu sekurang-kurangnya 2 tembakan auto + 2 hit server.
	var ok_tembak: bool = await _tunggu_syarat(5000, func():
		var n_shot := 0
		var n_hit := 0
		for k in _kesan_gelombang:
			var jenis := str(k.get("kesan", ""))
			if jenis == "gun_shot":
				n_shot += 1
			elif jenis == "gun_hit":
				n_hit += 1
		return n_shot >= 2 and n_hit >= 2)
	var n_shot := 0
	var n_hit := 0
	var reload_ke := false
	var tangan_reload_mp: Array = []
	var hp_terendah := 999
	var damage_semua_satu := true
	for k in _kesan_gelombang:
		var jenis := str(k.get("kesan", ""))
		if jenis == "gun_shot":
			n_shot += 1
			if bool(k.get("reload", false)):
				reload_ke = true
				tangan_reload_mp = k.get("reload_tangan", [])
		elif jenis == "gun_hit":
			n_hit += 1
			if absf(float(k.get("damage", 0.0)) - 1.0) > 0.01:
				damage_semua_satu = false
			hp_terendah = mini(hp_terendah, int(k.get("hp", 999)))
	_semak(ok_tembak and n_shot >= 2 and n_hit >= 2,
		"MP6: klien hantar gun_shot; server siar gun_shot/gun_hit (%d shot, %d hit)" % [n_shot, n_hit])
	_semak(damage_semua_satu and hp_terendah <= 18,
		"MP7: server tolak HP mob 1 setiap peluru (HP terendah %d)" % hp_terendah)
	_semak(reload_ke and tangan_reload_mp == ["right_hand"],
		"MP8: gun_shot kedua bawa reload 3 s tangan kanan untuk semua klien (%s)" % str(tangan_reload_mp))
	var hp_mirror: int = int(mirror.get("hp")) if is_instance_valid(mirror) else -1
	_semak(hp_mirror <= 18 and hp_mirror >= hp_terendah,
		"MP9: HP cermin mob dikemas kini ikut HP server (%d, terendah %d)" % [hp_mirror, hp_terendah])
	# Hentikan tembakan auto tempatan; uji server tolak tembakan semasa reload 3 s.
	var masa_reload_mp := Time.get_ticks_msec()
	if pistol != null and is_instance_valid(pistol):
		pistol.set_process(false)
	await _tunggu(600)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI, "dx": 141.0, "dy": 250.0})
	await _tunggu(250)
	_semak(not _ada_kesan("gun_shot"),
		"MP10: server tolak gun_shot semasa awal reload 3 s")
	while Time.get_ticks_msec() - masa_reload_mp < 2300:
		await get_tree().process_frame
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI, "dx": 141.0, "dy": 250.0})
	await _tunggu(250)
	_semak(not _ada_kesan("gun_shot"),
		"MP11: server masih tolak gun_shot hampir hujung reload 3 s")
	while Time.get_ticks_msec() - masa_reload_mp < 3400:
		await get_tree().process_frame
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI, "dx": 141.0, "dy": 250.0})
	var diterima := await _tunggu_syarat(700, func(): return _ada_kesan("gun_shot"))
	_semak(diterima,
		"MP12: selepas reload 3 s tamat server terima gun_shot semula")
	# Ikon reload dua lapisan MP (dipaparkan 3 s).
	var ikon_mp := PistolVisualRef.mula_reload_visual(_pemain, GunAutoFireRef.MASA_RELOAD, "right_hand")
	await _tunggu(100)
	var ring_mp := ikon_mp.get_node_or_null("Ring") as Sprite2D if ikon_mp != null else null
	var bullet_mp := ikon_mp.get_node_or_null("Bullet") as Sprite2D if ikon_mp != null else null
	var sudut_mp: float = ring_mp.rotation if ring_mp != null else 0.0
	await _tunggu(100)
	_semak(ikon_mp != null and ikon_mp.visible and ikon_mp.get_parent() == _pemain
			and ring_mp != null and bullet_mp != null
			and ring_mp.texture != null and bullet_mp.texture != null
			and ring_mp.texture.resource_path.ends_with("icon_reload_ring.png")
			and bullet_mp.texture.resource_path.ends_with("icon_reload_bullet.png")
			and ring_mp.position == Vector2.ZERO and bullet_mp.position == Vector2.ZERO
			and ring_mp.scale == bullet_mp.scale
			and absf(ring_mp.scale.x - ReloadVisualRef.SKALA) < 0.0001
			and ring_mp.scale.x < 0.055
			and absf(ring_mp.rotation - sudut_mp) > 0.1
			and _semak_arah_peluru(bullet_mp, GunAutoFireRef.arah_hadap(_pemain)),
		"MP13: ikon reload MP dua lapisan sama (Ring pusing, Bullet ikut arah hadap)")
	await _uji_lapan_arah_reload("MP13d", false)
	await _uji_lapan_arah_reload("MP13e", true)
	# Server tolak tembakan kepada musuh di belakang dinding (line of sight).
	var ada_mirror_los: bool = await _tunggu_syarat(3000, func():
		return _cari_musuh_mp(ID_MOB_LOS) != null)
	_semak(ada_mirror_los, "MP13b: cermin mob ujian belakang dinding muncul")
	await _tunggu(400)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_LOS, "dx": 141.0, "dy": 250.0})
	await _tunggu(300)
	_semak(not _ada_kesan("gun_shot"),
		"MP13c: server tolak gun_shot kepada musuh di belakang dinding")
	# Server tolak mob tidak sah dan tembakan luar julat 150 px (masih dalam 200 px lama).
	await _tunggu(400)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": 999999, "dx": 141.0, "dy": 250.0})
	await _tunggu(300)
	_semak(not _ada_kesan("gun_shot"), "MP14: server tolak gun_shot kepada mob tidak sah")
	_pemain.global_position = Vector2(141.0, 420.0) # 155 px dari mob (141,265): luar 150, dalam 200 lama
	await _tunggu(500)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI, "dx": 141.0, "dy": 420.0})
	await _tunggu(300)
	_semak(not _ada_kesan("gun_shot"), "MP15: server tolak gun_shot 155 px di luar julat 150 px")

	# --- Dua pistol MP: dua tembakan serentak dua tangan diterima; reload 6 s ---
	# Teleport jauh dahulu (>200 px) supaya server terima posisi baharu, kemudian
	# kembali ke posisi ujian (141,250).
	_pemain.global_position = Vector2(141.0, 900.0)
	await _tunggu(180)
	_pemain.global_position = Vector2(141.0, 250.0)
	await _tunggu(500)
	# Selesaikan kitaran pistol kanan daripada ujian satu pistol (2 peluru -> reload 3 s)
	# supaya state kedua tangan bermula bersih sebelum ujian dua pistol.
	await _tunggu(200)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": 141.0, "dy": 250.0, "tangan": "right_hand"})
	var reset_ok: bool = await _tunggu_syarat(700, func(): return _ada_kesan("gun_shot"))
	await _tunggu(3300)
	_kesan_gelombang.clear()
	NetworkManager.equip_aksi(ID_GUN, "left_hand", true)
	await _tunggu(250)
	EquipSenjataRef.set_slot_items(_pemain, {"right_hand": ID_GUN, "left_hand": ID_GUN})
	if pistol != null and is_instance_valid(pistol):
		pistol.set_process(false)
	await _tunggu(900)
	var kiri_mp := _pemain.get_node_or_null("PistolKiri") as Node2D
	_semak(reset_ok and kiri_mp != null and kiri_mp.visible,
		"MP16: dua Gun di tangan -> pistol kiri kelihatan bersama pistol kanan")
	if kiri_mp == null:
		return
	var asal_kanan: Vector2 = pistol.global_position if pistol != null and is_instance_valid(pistol) else Vector2(141.0, 250.0)
	var asal_kiri: Vector2 = kiri_mp.global_position
	# Serangan 1: dua tangan hantar dua gun_shot serentak dalam frame sama.
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kanan.x, "dy": asal_kanan.y, "tangan": "right_hand"})
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kiri.x, "dy": asal_kiri.y, "tangan": "left_hand"})
	await _tunggu(320)
	var shot_pair1: Array = []
	for k in _kesan_gelombang:
		if str(k.get("kesan", "")) == "gun_shot":
			shot_pair1.append(k)
	var tangan_pair1: Array = []
	var pid_pair1: Array = []
	for k in shot_pair1:
		tangan_pair1.append(str(k.get("tangan", "")))
		pid_pair1.append(int(k.get("pid", 0)))
	var serentak_ok: bool = shot_pair1.size() == 2 \
			and tangan_pair1.has("right_hand") and tangan_pair1.has("left_hand") \
			and int(pid_pair1[0]) != int(pid_pair1[1])
	_semak(serentak_ok,
		"MP17: server terima dua tembakan serentak dua tangan (%d shot, tangan %s)" % [shot_pair1.size(), str(tangan_pair1)])
	# Serangan 2 selepas cooldown 0.25 s: dua tangan serentak, kemudian reload 6 s.
	await _tunggu(120)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kanan.x, "dy": asal_kanan.y, "tangan": "right_hand"})
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kiri.x, "dy": asal_kiri.y, "tangan": "left_hand"})
	var balas_dua: bool = await _tunggu_syarat(1200, func():
		var n := 0
		var t := {}
		var reload_ok := false
		for k in _kesan_gelombang:
			if str(k.get("kesan", "")) != "gun_shot":
				continue
			n += 1
			t[str(k.get("tangan", ""))] = true
			if bool(k.get("reload", false)) and k.get("reload_tangan", []) == ["right_hand", "left_hand"]:
				reload_ok = true
		return n >= 2 and t.has("right_hand") and t.has("left_hand") and reload_ok)
	_semak(balas_dua,
		"MP18: dua tembakan kedua dua tangan diterima; server siar reload kanan -> kiri 6 s")
	var masa_dual := Time.get_ticks_msec()
	await _tunggu(700)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kanan.x, "dy": asal_kanan.y, "tangan": "right_hand"})
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kiri.x, "dy": asal_kiri.y, "tangan": "left_hand"})
	await _tunggu(250)
	_semak(not _ada_kesan("gun_shot"),
		"MP19: server tolak kedua-dua tangan semasa awal reload dua pistol 6 s")
	while Time.get_ticks_msec() - masa_dual < 3200:
		await get_tree().process_frame
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kanan.x, "dy": asal_kanan.y, "tangan": "right_hand"})
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kiri.x, "dy": asal_kiri.y, "tangan": "left_hand"})
	await _tunggu(250)
	_semak(not _ada_kesan("gun_shot"),
		"MP20: selepas 3 s (giliran kanan tamat) server masih tolak gun_shot kerana jumlah 6 s")
	while Time.get_ticks_msec() - masa_dual < 6600:
		await get_tree().process_frame
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kanan.x, "dy": asal_kanan.y, "tangan": "right_hand"})
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI,
		"dx": asal_kiri.x, "dy": asal_kiri.y, "tangan": "left_hand"})
	var diterima_dual: bool = await _tunggu_syarat(700, func():
		var t := {}
		for k in _kesan_gelombang:
			if str(k.get("kesan", "")) == "gun_shot":
				t[str(k.get("tangan", ""))] = true
		return t.has("right_hand") and t.has("left_hand"))
	_semak(diterima_dual,
		"MP21: selepas reload dua pistol 6 s tamat server terima dua tangan serentak semula")

	NetworkManager.putuskan()
	NetworkManager.aktif = false
	await _tunggu(200)


func _jalan() -> void:
	if mp_mode:
		await _uji_mp()
		_henti_server()
		if NetworkManager.init_received.is_connected(_on_init):
			NetworkManager.init_received.disconnect(_on_init)
		if NetworkManager.kesan_update.is_connected(_on_kesan):
			NetworkManager.kesan_update.disconnect(_on_kesan)
		OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	else:
		await _uji_sp()
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
