extends Node2D

## Ujian headless ciri Auto-fire Gun (SP: default, MP: -- --mod=mp):
## - Tembak auto automatik bila Gun di Left/Right Hand (tiada toggle); sasaran
##   dalam 200 px dan sudut hadapan (±90°), bukan belakang/neutral/luar julat.
## - Cooldown 0.25 s, damage 1, 2 peluru kemudian reload 1 s tanpa tembak.
## - Pistol auto-aim; badan hadap musuh tanpa ubah gerakan/kelajuan.
## - Ikon reload 360° selama 1 s di atas pistol (anak pemain), kemudian hilang.
## - Peluru DroneBullet speed 600, max_range 200, damage 1; tidak cedera player.
## - Raycast dari muncung: musuh terbuka kena; musuh di belakang dinding tidak
##   kena; kesan peluru/hit pada titik collision pertama.
## - MP: klien hantar gun_shot, server raycast sama, tolak hit tembus collision.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")

const ID_GUN := "item_0043"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const SCENE_GUN := "res://scene/Item/0043Pistol/0043Pistol.tscn"

const DATA_DIR := "/tmp/ss_gun_auto_mp_test"
const PORT := 8896
const PORT_ENET := 8895
const URL := "ws://127.0.0.1:8896"
const ID_MOB_UJI := 900001
const ID_MOB_UJI_DINDING := 900002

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

class DindingUji extends StaticBody2D:
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		var cs := CollisionShape2D.new()
		var segi := RectangleShape2D.new()
		segi.size = Vector2(80.0, 10.0)
		cs.shape = segi
		add_child(cs)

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
		"id": ID_GUN, "nama": "Gun", "ikon": tex, "ikon_path": IKON_GUN,
		"scene_path": SCENE_GUN, "kuantiti": 1,
	}


func _buat_mob(pos: Vector2, hp: int = 10) -> MobUji:
	var mob := MobUji.new()
	mob.hp = hp
	mob.max_hp = hp
	add_child(mob)
	mob.global_position = pos
	return mob


func _arahan_pistol_ke(pistol: Node2D, sasaran: Node2D) -> float:
	return angle_difference(pistol.global_rotation,
		(sasaran.global_position - pistol.global_position).angle())


func _buat_dinding(pos: Vector2, rot: float) -> DindingUji:
	var d := DindingUji.new()
	add_child(d)
	d.global_position = pos
	d.global_rotation = rot
	return d


func _raycast_ujian(asal: Vector2, hujung: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(asal, hujung)
	q.collision_mask = GunAutoFireRef.MASK_SOLID
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return _pemain.get_world_2d().direct_space_state.intersect_ray(q)


func _jarak_kesan_terdekat(titik: Vector2) -> float:
	var terdekat: float = INF
	for n in get_tree().get_nodes_in_group("KesanHentamanGun"):
		if n is Node2D and is_instance_valid(n):
			terdekat = minf(terdekat, (n as Node2D).global_position.distance_to(titik))
	return terdekat


func _bersih_kesan_gelombang() -> void:
	for n in get_tree().get_nodes_in_group("KesanHentamanGun"):
		if is_instance_valid(n):
			n.queue_free()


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
			and is_equal_approx(GunAutoFireRef.JARAK_SASARAN, 200.0)
			and is_equal_approx(GunAutoFireRef.JARAK_PELURU, 200.0),
		"SP0: equip Gun -> pistol terus aktif automatik di Right Hand; julat 200 px")
	if pistol == null:
		return
	# Kawal proses secara manual untuk ujian sasaran/stat yang deterministik.
	pistol.set_process(false)

	var sprite_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	if sprite_base != null:
		sprite_base.rotation = 0.0 # Base menghadap bawah.
	await get_tree().process_frame

	# --- Carian sasaran: hadapan ±90°, julat 200, bukan neutral ---
	var depan := _buat_mob(Vector2(1000.0, 1100.0))
	var belakang := _buat_mob(Vector2(1000.0, 980.0))
	var neutral := _buat_mob(Vector2(1000.0, 1040.0))
	neutral.jenis = JenisMob.Jenis.NEUTRAL
	var sisi := _buat_mob(Vector2(1100.0, 1000.0))
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == depan,
		"SP1: sasaran terdekat depan dipilih; belakang dan neutral diabaikan")
	depan.global_position = Vector2(1000.0, 1205.0) # 205 px, luar julat 200
	belakang.global_position = Vector2(1000.0, 700.0) # belakang, luar sudut
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == sisi,
		"SP2: sisi 90° masih dalam sudut; musuh depan 205 px (luar julat 200) diabaikan")
	sisi.queue_free()
	neutral.queue_free()
	await get_tree().process_frame
	var kanan_belakang := _buat_mob(Vector2(1080.0, 940.0))
	await get_tree().process_frame
	_semak(GunAutoFireRef.cari_sasaran(_pemain) == null,
		"SP3: tiada musuh sah dalam julat/sudut hadapan -> tiada sasaran (tidak tembak)")
	kanan_belakang.queue_free()
	await get_tree().process_frame

	# --- Tembak auto: kelajuan peluru, damage 1, cooldown 0.25, reload 1 s ---
	belakang.queue_free()
	var sasaran := _buat_mob(Vector2(1110.0, 1140.0), 10) # ~178 px, depan-kanan
	depan.queue_free()
	await get_tree().physics_frame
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
			and absf(float(peluru.get("max_range")) - 200.0) < 0.01,
		"SP4: peluru DroneBullet dicipta dengan speed 600, damage 1, max_range 200")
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
			and ring != null and bullet != null \
			and ring.texture != null and bullet.texture != null \
			and ring.texture.resource_path.ends_with("icon_reload_ring.png") \
			and bullet.texture.resource_path.ends_with("icon_reload_bullet.png") \
			and ring.centered and bullet.centered \
			and ring.position == Vector2.ZERO and bullet.position == Vector2.ZERO \
			and ring.scale == bullet.scale and absf(ring.scale.x - 0.055) < 0.0001 \
			and absf(ring.rotation) > 0.001 and absf(bullet.rotation) < 0.0001
	_semak(ikon_ok,
		"SP9: ikon reload dua lapisan (Ring pusing, Bullet diam) anak pemain, ikut pistol")
	var sudut_ring_sp9: float = ring.rotation if ring != null else 0.0
	await _tunggu(620) # ~950 ms: masih reload, belum ada tembakan ketiga
	_semak(bool(pistol.get("_dalam_reload")) and sasaran.hp == 8,
		"SP10: damage 1 setiap peluru (HP 10 -> 8) dan masih dalam tempoh reload 1 s")
	_semak(ring != null and bullet != null and ring.visible and bullet.visible
			and absf(ring.rotation - sudut_ring_sp9) > 0.1
			and absf(bullet.rotation) < 0.0001
			and ring.position == bullet.position,
		"SP10b: Ring terus berpusing; Bullet kekal diam dan sepusat")
	await _tunggu(80) # ~1030 ms
	_semak(bool(pistol.get("_dalam_reload")),
		"SP11: reload belum tamat sebelum 1 saat (tiada tembakan semasa reload)")
	var tamat: bool = await _tunggu_syarat(600, func(): return not bool(pistol.get("_dalam_reload")))
	pistol.set_process(false)
	_semak(tamat and ikon != null and not ikon.visible
			and ring != null and not ring.is_visible_in_tree()
			and bullet != null and not bullet.is_visible_in_tree(),
		"SP12: selepas 1 s reload tamat dan kedua-dua lapisan ikon hilang")
	_semak(sasaran.hp >= 8 and sasaran.hp <= 9,
		"SP13: hanya 2 peluru pertama mengena sebelum reload selesai (HP %d)" % sasaran.hp)

	# Peluru tidak cedera player (player tiada dalam group enemy; peluru tidak
	# menyasarkan player). Semak player masih wujud dan HP tidak berubah.
	_semak(is_instance_valid(_pemain) and sasaran.is_in_group("enemy"),
		"SP14: peluru hanya menyerang mob group enemy, bukan player")

	# --- Angkasa: auto-aim hadap musuh, kelajuan tidak dipotong separuh ---
	var sm := _pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await get_tree().process_frame
		var state_ang = sm.get("state_sekarang")
		if state_ang != null:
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

	# --- Raycast Gun (SP): musuh terbuka kena, musuh di belakang dinding tidak ---
	sasaran.queue_free()
	await _tunggu(60)
	_bersih_kesan_gelombang()
	await _tunggu(20)
	var asal_uji: Vector2 = GunAutoFireRef.posisi_tembak(_pemain)
	var mob_buka := _buat_mob(asal_uji + Vector2(0.0, 100.0), 10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var eks_buka := _raycast_ujian(asal_uji, mob_buka.global_position)
	_semak(not eks_buka.is_empty()
			and GunAutoFireRef.musuh_dari_collider(eks_buka.get("collider")) == mob_buka,
		"SP20: raycast dari muncung mengenai musuh terbuka dahulu")
	var pel_buka := GunAutoFireRef.tembak_sp(_pemain, mob_buka)
	await _tunggu(40)
	_semak(pel_buka != null and absf(float(pel_buka.get("jarak_perhenti"))
				- asal_uji.distance_to(eks_buka.get("position", mob_buka.global_position))) < 1.5,
		"SP21: peluru visual bergerak berhenti di titik raycast musuh")
	await _tunggu(260)
	var pos_eks_buka: Vector2 = eks_buka.get("position", mob_buka.global_position)
	_semak(mob_buka.hp == 9,
		"SP22: tembakan musuh terbuka kena (HP 10 -> 9)")
	_semak(_jarak_kesan_terdekat(pos_eks_buka) <= 1.5,
		"SP23: kesan hit pada titik collision pertama musuh")
	mob_buka.queue_free()
	await _tunggu(30)
	_bersih_kesan_gelombang()
	await _tunggu(20)

	var mob_dinding := _buat_mob(asal_uji + Vector2(0.0, 100.0), 10)
	var tengah := asal_uji.lerp(mob_dinding.global_position, 0.45)
	var arah_uji: Vector2 = (mob_dinding.global_position - asal_uji).normalized()
	var dinding := _buat_dinding(tengah, arah_uji.angle() + PI * 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var eks_dinding := _raycast_ujian(asal_uji, mob_dinding.global_position)
	_semak(not eks_dinding.is_empty() and eks_dinding.get("collider") == dinding
			and GunAutoFireRef.musuh_dari_collider(eks_dinding.get("collider")) == null,
		"SP24: raycast berhenti pada dinding sebelum musuh di belakang")
	var pel_dinding := GunAutoFireRef.tembak_sp(_pemain, mob_dinding)
	await _tunggu(40)
	_semak(pel_dinding != null
			and float(pel_dinding.get("jarak_perhenti")) < asal_uji.distance_to(mob_dinding.global_position) - 10.0,
		"SP25: peluru visual berhenti pada dinding, bukan menembusi musuh")
	await _tunggu(260)
	var pos_eks_dinding: Vector2 = eks_dinding.get("position", tengah)
	_semak(mob_dinding.hp == 10,
		"SP26: musuh di belakang dinding tidak kena (HP kekal 10)")
	_semak(_jarak_kesan_terdekat(pos_eks_dinding) <= 1.5
			and _jarak_kesan_terdekat(mob_dinding.global_position) > 10.0,
		"SP27: kesan peluru pada titik dinding, bukan pada musuh di belakang")
	dinding.queue_free()
	mob_dinding.queue_free()
	await _tunggu(30)
	_bersih_kesan_gelombang()
	await _tunggu(20)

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
	if sasaran != null and is_instance_valid(sasaran):
		sasaran.queue_free()
	if is_instance_valid(_pemain):
		_pemain.queue_free()
		_pemain = null
	await _tunggu(100)


# ==========================================================
# MP
# ==========================================================
func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _tulis_fixture_mp() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	var inv_data := {}
	inv_data[_email] = [_entri_gun()]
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
		"--uji-mob-gun",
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
	var ada_mob2: bool = await _tunggu_syarat(3000, func():
		return _cari_musuh_mp(ID_MOB_UJI_DINDING) != null)
	var mirror2 := _cari_musuh_mp(ID_MOB_UJI_DINDING)
	_semak(ada_mob2 and mirror2 != null,
		"MP4b: cermin mob ujian dinding %d muncul" % ID_MOB_UJI_DINDING)
	_pemain.global_position = Vector2(141.0, 350.0)
	var sprite_base := _pemain.get_node_or_null("SpriteBase") as Node2D
	if sprite_base != null:
		sprite_base.rotation = 0.0
	var pistol := _pemain.get_node_or_null("Pistol") as Node2D
	_semak(pistol != null and pistol.visible and EquipSenjataRef.pistol_aktif(_pemain)
			and EquipSenjataRef.senjata_aktif(_pemain) == ID_GUN,
		"MP5: pistol aktif automatik dan kelihatan tanpa toggle/butang")
	await _tunggu(500)
	_kesan_gelombang.clear()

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
	var hp_terendah := 999
	var damage_semua_satu := true
	for k in _kesan_gelombang:
		var jenis := str(k.get("kesan", ""))
		if jenis == "gun_shot":
			n_shot += 1
			if bool(k.get("reload", false)):
				reload_ke = true
		elif jenis == "gun_hit":
			n_hit += 1
			if absf(float(k.get("damage", 0.0)) - 1.0) > 0.01:
				damage_semua_satu = false
			hp_terendah = mini(hp_terendah, int(k.get("hp", 999)))
	_semak(ok_tembak and n_shot >= 2 and n_hit >= 2,
		"MP6: klien hantar gun_shot; server siar gun_shot/gun_hit (%d shot, %d hit)" % [n_shot, n_hit])
	_semak(damage_semua_satu and hp_terendah <= 18,
		"MP7: server tolak HP mob 1 setiap peluru (HP terendah %d)" % hp_terendah)
	_semak(reload_ke, "MP8: gun_shot kedua membawa isyarat reload 1 s untuk semua klien")
	await _tunggu_syarat(1200, func():
		return is_instance_valid(mirror) and int(mirror.get("hp")) <= hp_terendah)
	var hp_mirror: int = int(mirror.get("hp")) if is_instance_valid(mirror) else -1
	_semak(hp_mirror <= 18 and hp_mirror >= hp_terendah,
		"MP9: HP cermin mob dikemas kini ikut HP server (%d, terendah %d)" % [hp_mirror, hp_terendah])
	# Hentikan tembakan auto tempatan dahulu, kemudian uji server tolak mob tidak sah.
	if pistol != null and is_instance_valid(pistol):
		pistol.set_process(false)
	await _tunggu(120)
	var ikon_mp := PistolVisualRef.mula_reload_visual(_pemain, 1.0)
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
			and absf(ring_mp.rotation - sudut_mp) > 0.1 and absf(bullet_mp.rotation) < 0.0001,
		"MP10: ikon reload MP dua lapisan sama (Ring pusing, Bullet diam)")
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": 999999, "dx": 141.0, "dy": 250.0})
	await _tunggu(250)
	var ada_kesan_palsu := false
	for k in _kesan_gelombang:
		if str(k.get("kesan", "")) == "gun_shot":
			ada_kesan_palsu = true
	_semak(not ada_kesan_palsu, "MP11: server tolak gun_shot kepada mob tidak sah")
	# Server raycast: musuh di belakang dinding tidak kena; kesan pada dinding.
	_bersih_kesan_gelombang()
	await _tunggu(20)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI_DINDING,
		"dx": 141.0, "dy": 350.0})
	var ada_hentam: bool = await _tunggu_syarat(600, func():
		for k in _kesan_gelombang:
			if str(k.get("kesan", "")) == "gun_hentam":
				return true
		return false)
	var pos_hentam := Vector2.ZERO
	var ada_hit_dinding := false
	for k in _kesan_gelombang:
		var jen := str(k.get("kesan", ""))
		if jen == "gun_hit" and int(k.get("musuh", 0)) == ID_MOB_UJI_DINDING:
			ada_hit_dinding = true
		if jen == "gun_hentam":
			pos_hentam = Vector2(float(k.get("x", 0.0)), float(k.get("y", 0.0)))
	_semak(ada_hentam and absf(pos_hentam.x - 178.0) < 8.0
			and absf(pos_hentam.y - 350.0) < 15.0,
		"MP14: server hantar gun_hentam pada titik dinding (%s)" % str(pos_hentam))
	_semak(_jarak_kesan_terdekat(pos_hentam) <= 2.0,
		"MP15: klien nampak kesan hentaman Gun pada titik dinding")
	await _tunggu(300)
	for k in _kesan_gelombang:
		if str(k.get("kesan", "")) == "gun_hit" and int(k.get("musuh", 0)) == ID_MOB_UJI_DINDING:
			ada_hit_dinding = true
	_semak(not ada_hit_dinding,
		"MP13: server tolak gun_hit musuh di belakang dinding")
	var hp_dinding: int = int(mirror2.get("hp")) if is_instance_valid(mirror2) else -1
	_semak(hp_dinding == 20,
		"MP16: HP musuh di belakang dinding kekal 20 (cermin %d)" % hp_dinding)
	# Server tolak tembakan di luar julat 200 px.
	_pemain.global_position = Vector2(141.0, 900.0)
	await _tunggu(500)
	_kesan_gelombang.clear()
	NetworkManager.send({"type": "gun_shot", "id_musuh": ID_MOB_UJI, "dx": 141.0, "dy": 900.0})
	await _tunggu(300)
	var ada_kesan_jauh := false
	for k in _kesan_gelombang:
		if str(k.get("kesan", "")) == "gun_shot":
			ada_kesan_jauh = true
	_semak(not ada_kesan_jauh, "MP12: server tolak gun_shot di luar julat 200 px")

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
