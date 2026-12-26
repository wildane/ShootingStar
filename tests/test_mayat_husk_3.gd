extends Node2D

## Ujian regresi mayat husk tepat 3 ketukan:
## - MayatHusk.tscn: jumlah_harvest = 3, had_harvest = 3; sela_harvest,
##   masa_muncul, rupa dan drop HuskSlime kekal.
## - SP: ketukan berturut-turut dan sentuhan tahan (banyak panggilan _process)
##   beri tepat 3 drop (1 setiap ketukan), mayat hilang; ketukan ke-4 tiada kesan.
## - MP: server kira baki (harvest_server), klien cermin ikut set_baki_server
##   dan tidak boleh harvest tempatan; paket berulang tidak tolak baki berganda.
## - Varian husk (HuskLurker, Raider, Boss) yang menulis jumlah_harvest ikut
##   max_hp tetap menghasilkan mayat tepat 3 ketukan.

const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")

var lulus: bool = true


class DropKira extends Node2D:
	var panggilan: int = 0
	var banyak: Array = []

	func trigger_drop(banyak_drop: int = 1) -> void:
		panggilan += 1
		banyak.append(banyak_drop)


func _ready() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _buat_mayat(dari_server: bool = false, jumlah_override: int = 0) -> Node2D:
	var mayat: Node2D = MAYAT_HUSK.instantiate()
	if jumlah_override > 0:
		# Simulasi HuskLurker/AquaHuskMiniBoss yang tulis jumlah_harvest ikut max_hp.
		mayat.set("jumlah_harvest", jumlah_override)
	mayat.set("masa_muncul", 0.0)
	mayat.set_process(false)
	if dari_server:
		mayat.set_meta("dari_server", true)
	add_child(mayat)
	mayat.global_position = Vector2(5000.0, 5000.0)
	return mayat


func _pasang_kira_drop(mayat: Node2D) -> DropKira:
	var lama := mayat.get_node_or_null("DropComponent")
	if lama != null:
		mayat.remove_child(lama)
		lama.queue_free()
	var kira := DropKira.new()
	kira.name = "DropComponent"
	mayat.add_child(kira)
	return kira


func _mayat_baru(sebelum: int) -> Array:
	var hasil: Array = []
	var n: int = 0
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m is Node2D and is_instance_valid(m) and (m as Node).get_parent() == self:
			n += 1
			if n > sebelum:
				hasil.append(m)
	return hasil


func _jumlah_mayat() -> int:
	var n: int = 0
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m is Node2D and is_instance_valid(m) and (m as Node).get_parent() == self:
			n += 1
	return n


func _sudah_hilang(nod) -> bool:
	return not is_instance_valid(nod) or (nod as Node).is_queued_for_deletion() \
		or not (nod as Node).is_inside_tree()


func _semak_banyak_satu(kira: DropKira) -> bool:
	if kira.banyak.size() != 3:
		return false
	for b in kira.banyak:
		if int(b) != 1:
			return false
	return true


func _jalan() -> void:
	# --- 1) Nilai scene MayatHusk ---
	var contoh: Node2D = MAYAT_HUSK.instantiate()
	_semak(int(contoh.get("jumlah_harvest")) == 3, "MayatHusk jumlah_harvest = 3")
	_semak(int(contoh.get("had_harvest")) == 3, "MayatHusk had_harvest = 3")
	_semak(is_equal_approx(float(contoh.get("sela_harvest")), 1.0),
		"MayatHusk sela_harvest kekal 1.0")
	_semak(is_equal_approx(float(contoh.get("masa_muncul")), 0.15),
		"MayatHusk masa_muncul kekal 0.15")
	var drop_contoh := contoh.get_node_or_null("DropComponent")
	var skala_sprite: Vector2 = Vector2.ZERO
	var jejari_kolider: float = 0.0
	var sprite_contoh := contoh.get_node_or_null("Sprite2D") as Sprite2D
	if sprite_contoh != null:
		skala_sprite = sprite_contoh.scale
	var bentuk_contoh := contoh.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk_contoh != null and bentuk_contoh.shape is CircleShape2D:
		jejari_kolider = (bentuk_contoh.shape as CircleShape2D).radius
	_semak(is_equal_approx(skala_sprite.x, 0.34) and is_equal_approx(skala_sprite.y, 0.34)
			and is_equal_approx(jejari_kolider, 12.0),
		"MayatHusk rupa dan collider kekal (skala 0.34, radius 12)")
	var drop_ok: bool = false
	if drop_contoh != null and drop_contoh.get("drop_scenes") != null:
		var senarai_drop: Array = drop_contoh.get("drop_scenes")
		var peratus_drop: Array = drop_contoh.get("drop_percentages")
		drop_ok = senarai_drop.size() == 1 and peratus_drop.size() == 1 \
			and str((senarai_drop[0] as PackedScene).resource_path).ends_with("/HuskSlime.tscn") \
			and is_equal_approx(float(peratus_drop[0]), 100.0)
	_semak(drop_ok, "MayatHusk drop HuskSlime 100% kekal")
	contoh.free()

	# --- 2) SP: ketukan berturut-turut, tepat 3 drop, ketukan ke-4..6 tiada kesan ---
	var mayat_sp := _buat_mayat()
	var kira_sp := _pasang_kira_drop(mayat_sp)
	await _tunggu_proses(1)
	_semak(int(mayat_sp.call("baki_harvest")) == 3,
		"SP: baki awal mayat husk = 3")
	mayat_sp.call("harvest")
	_semak(int(mayat_sp.call("baki_harvest")) == 2 and kira_sp.panggilan == 1
			and not mayat_sp.is_queued_for_deletion(),
		"SP: ketukan 1 tolak baki 3->2 dan trigger_drop sekali")
	mayat_sp.call("harvest")
	_semak(int(mayat_sp.call("baki_harvest")) == 1 and kira_sp.panggilan == 2
			and not mayat_sp.is_queued_for_deletion(),
		"SP: ketukan 2 tolak baki 2->1 dan trigger_drop sekali")
	mayat_sp.call("harvest")
	_semak(int(mayat_sp.call("baki_harvest")) == 0 and kira_sp.panggilan == 3
			and mayat_sp.is_queued_for_deletion(),
		"SP: ketukan 3 tolak baki 1->0, trigger_drop dan mayat hilang")
	for _i in 3:
		mayat_sp.call("harvest")
	_semak(int(mayat_sp.call("baki_harvest")) == 0 and kira_sp.panggilan == 3
			and _semak_banyak_satu(kira_sp),
		"SP: ketukan 4..6 tiada kesan dan setiap ketukan beri 1 drop")
	await _tunggu_proses(2)
	_semak(_sudah_hilang(mayat_sp),
		"SP: mayat sudah dibuang selepas ketukan ke-3")

	# --- 2b) SP tahan sentuhan: banyak _process tidak lebih 3 ketukan ---
	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu_proses(4)
	astro.set_meta("local", true)
	EquipSenjataRef.set_slot_items(astro, {"right_hand": "item_0044"})
	var bentuk_pemain := astro.get_node("CollisionShape2D").shape as CapsuleShape2D
	var jejari_pemain: float = bentuk_pemain.radius if bentuk_pemain != null else 4.0735
	var jarak_dalam: float = 12.0 + jejari_pemain + 6.0
	var sm = astro.get_node("StateMachine")
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu_proses(2)
	var spr_base := astro.get_node_or_null("SpriteBase") as Sprite2D
	if spr_base != null:
		spr_base.rotation = 0.0
	var pos_mayat_tahan := Vector2(0.0, 2000.0)
	var mayat_tahan := _buat_mayat()
	mayat_tahan.global_position = pos_mayat_tahan
	var kira_tahan := _pasang_kira_drop(mayat_tahan)
	astro.global_position = pos_mayat_tahan + Vector2(0.0, -jarak_dalam)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var kali_dipanggil: int = 0
	for _i in 120:
		if _sudah_hilang(mayat_tahan):
			break
		mayat_tahan.call("_process", 0.1)
		kali_dipanggil += 1
	_semak(kira_tahan.panggilan == 3 and _semak_banyak_satu(kira_tahan),
		"SP tahan: 12 saat sentuh beri tepat 3 ketukan, 1 drop setiap ketukan (dapat %d ketukan dalam %d panggilan)"
		% [kira_tahan.panggilan, kali_dipanggil])
	var habis: bool = _sudah_hilang(mayat_tahan)
	if is_instance_valid(mayat_tahan):
		mayat_tahan.call("harvest")
	_semak(kira_tahan.panggilan == 3 and _semak_banyak_satu(kira_tahan) and habis,
		"SP tahan: ketukan ke-4 tiada kesan dan mayat habis (baki 0)")
	await _tunggu_proses(2)
	_semak(_sudah_hilang(mayat_tahan),
		"SP tahan: mayat hilang selepas ketukan ke-3")
	astro.queue_free()
	await _tunggu_proses(2)

	# --- 3) MP server: mod_server + harvest_server, tepat 3 walaupun jumlah 10 ---
	NetworkManager.mod_server = true
	var mayat_srv := _buat_mayat(false, 10)
	var kira_srv := _pasang_kira_drop(mayat_srv)
	await _tunggu_proses(1)
	_semak(int(mayat_srv.call("baki_harvest")) == 3
			and int(mayat_srv.get("jumlah_harvest")) == 3,
		"MP server: jumlah_harvest 10 (max_hp) dihadkan 3 (baki %d)"
		% int(mayat_srv.call("baki_harvest")))
	mayat_srv.call("harvest")
	_semak(int(mayat_srv.call("baki_harvest")) == 3 and kira_srv.panggilan == 0,
		"MP server: harvest() tempatan tidak tolak baki mayat server")
	var jangka := [2, 1, 0]
	for i in jangka.size():
		mayat_srv.call("harvest_server")
		var terakhir: bool = int(jangka[i]) == 0
		_semak(int(mayat_srv.call("baki_harvest")) == int(jangka[i])
				and kira_srv.panggilan == 0
				and mayat_srv.is_queued_for_deletion() == terakhir,
			"MP server: ketukan %d baki -> %d (drop diurus server)" % [i + 1, int(jangka[i])])
	for _i in 2:
		mayat_srv.call("harvest_server")
	_semak(int(mayat_srv.call("baki_harvest")) == 0 and kira_srv.panggilan == 0,
		"MP server: ketukan 4..5 tiada kesan")
	await _tunggu_proses(2)
	NetworkManager.mod_server = false

	# --- 4) MP klien: cermin dari server ikut baki server, bukan jumlah_harvest ---
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.set("_mayat_server", {})
	mw.set("_sentuh_mayat", {})
	mw.set("_pemain_jauh", {})
	mw.set("_mayat_state_terakhir", {})
	mw.call("_spawn_mayat_server", "77", Vector2(6000.0, 6000.0), 0.0, 10, 3, 1.0,
		"res://scene/Mob/MayatHusk.tscn", {})
	await _tunggu_proses(1)
	var cermin = mw.get("_mayat_server").get("77")
	_semak(cermin != null and is_instance_valid(cermin) and (cermin as Node).is_in_group("MayatServer")
			and not (cermin as Node).is_in_group("Mayat")
			and bool((cermin as Node).get_meta("dari_server", false)),
		"MP klien: cermin mayat husk server dicipta tanpa kumpulan Mayat")
	if cermin == null or not is_instance_valid(cermin):
		_semak(false, "MP klien: cermin mayat tiada untuk diuji")
		mw.queue_free()
		NetworkManager.aktif = false
		NetworkManager.is_ready = false
		NetworkManager.user_id = ""
		await _tunggu_proses(2)
		print("LULUS=%s" % str(lulus))
		get_tree().quit(0 if lulus else 1)
		return
	_semak(int(cermin.call("baki_harvest")) == 3
			and int(cermin.get("jumlah_harvest")) == 3,
		"MP klien: data server jumlah 10/baki 3 -> cermin 3")
	cermin.call("harvest")
	cermin.call("harvest_untuk_kapal")
	cermin.call("harvest_server")
	_semak(int(cermin.call("baki_harvest")) == 3,
		"MP klien: harvest tempatan/kapal/server pada cermin tidak tolak baki")
	cermin.call("set_baki_server", 9)
	_semak(int(cermin.call("baki_harvest")) == 3,
		"MP klien: set_baki_server(9) dihadkan 3")
	cermin.call("set_baki_server", 2)
	_semak(int(cermin.call("baki_harvest")) == 2,
		"MP klien: set_baki_server(2) ikut server")
	cermin.call("set_baki_server", 2)
	_semak(int(cermin.call("baki_harvest")) == 2,
		"MP klien: paket baki sama berulang tidak tolak baki berganda")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 77, "baki": 2, "oleh": 99, "sela_harvest": 1.0, "x": 6000.0, "y": 6000.0,
	})
	_semak(int(cermin.call("baki_harvest")) == 2,
		"MP klien: kesan mayat_harvest baki 2 (tak tolak baki cermin)")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 77, "baki": 1, "oleh": 99, "sela_harvest": 1.0, "x": 6000.0, "y": 6000.0,
	})
	_semak(int(cermin.call("baki_harvest")) == 1,
		"MP klien: kesan mayat_harvest baki 1")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 77, "baki": 1, "oleh": 99, "sela_harvest": 1.0, "x": 6000.0, "y": 6000.0,
	})
	_semak(int(cermin.call("baki_harvest")) == 1,
		"MP klien: kesan mayat_harvest berulang tidak tolak baki lagi")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 77, "baki": 0, "oleh": 99, "sela_harvest": 1.0, "x": 6000.0, "y": 6000.0,
	})
	_semak(not mw.get("_mayat_server").has("77") and _sudah_hilang(cermin),
		"MP klien: baki 0 membuang cermin mayat")
	mw.call("_main_kesan_mayat_harvest", {
		"id": 77, "baki": 0, "oleh": 99, "sela_harvest": 1.0, "x": 6000.0, "y": 6000.0,
	})
	_semak(true, "MP klien: kesan mayat_harvest ke-4 selepas habis tiada ralat")
	await _tunggu_proses(2)
	_semak(not mw.get("_mayat_server").has("77"),
		"MP klien: cermin mayat kekal dibuang")
	mw.queue_free()
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""
	await _tunggu_proses(2)

	# --- 5) Varian husk: semua kekal tepat 3 walaupun set jumlah ikut max_hp ---
	var sebelum := _jumlah_mayat()
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", 10)
	husk.set("hp", 10)
	add_child(husk)
	husk.set_physics_process(false)
	husk.set_process(false)
	await _tunggu_proses(2)
	husk.call("_tinggalkan_mayat")
	await _tunggu_proses(1)
	var mayat_husk := _mayat_baru(sebelum)
	_semak(mayat_husk.size() == 1
			and int((mayat_husk[0] as Node).call("baki_harvest")) == 3
			and int((mayat_husk[0] as Node).get("jumlah_harvest")) == 3,
		"HuskLurker max_hp 10: mayat tetap 3 ketukan (dapat %d)"
		% (int((mayat_husk[0] as Node).call("baki_harvest")) if mayat_husk.size() == 1 else -1))
	for m in mayat_husk:
		(m as Node).queue_free()
	husk.queue_free()
	await _tunggu_proses(2)

	sebelum = _jumlah_mayat()
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("max_hp", 5)
	raider.set("hp", 5)
	add_child(raider)
	raider.set("_dalam_teleport", false)
	raider.set_physics_process(false)
	raider.set_process(false)
	await _tunggu_proses(2)
	raider.call("_tinggalkan_mayat")
	await _tunggu_proses(1)
	var mayat_raider := _mayat_baru(sebelum)
	_semak(mayat_raider.size() == 1
			and int((mayat_raider[0] as Node).call("baki_harvest")) == 3,
		"Raider max_hp 5: mayat tetap 3 ketukan (dapat %d)"
		% (int((mayat_raider[0] as Node).call("baki_harvest")) if mayat_raider.size() == 1 else -1))
	for m in mayat_raider:
		(m as Node).queue_free()
	raider.queue_free()
	await _tunggu_proses(2)

	sebelum = _jumlah_mayat()
	var bos: CharacterBody2D = BOS.instantiate()
	bos.set("max_hp", 50)
	bos.set("hp", 50)
	bos.set("respawn_time", 9999.0)
	add_child(bos)
	bos.set_physics_process(false)
	bos.set_process(false)
	await _tunggu_proses(2)
	bos.call("_tinggalkan_mayat")
	await _tunggu_proses(1)
	var mayat_bos := _mayat_baru(sebelum)
	_semak(mayat_bos.size() == 1
			and int((mayat_bos[0] as Node).call("baki_harvest")) == 3,
		"Boss husk max_hp 50: mayat tetap 3 ketukan (dapat %d)"
		% (int((mayat_bos[0] as Node).call("baki_harvest")) if mayat_bos.size() == 1 else -1))
	for m in mayat_bos:
		(m as Node).queue_free()
	bos.queue_free()
	await _tunggu_proses(2)

	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
