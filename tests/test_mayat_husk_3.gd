extends Node2D

## Ujian mayat husk jumlah_harvest = 3:
## - MayatHusk.tscn: jumlah_harvest = 3; sela_harvest, masa_muncul dan drop kekal.
## - SP: ketukan ke-3 memicu trigger_drop dan mayat hilang; ketukan ke-4 tiada kesan.
## - MP: server kira baki (harvest_server), klien ikut set_baki_server dan tidak
##   boleh harvest tempatan.
## - Varian husk (HuskLurker, Raider, Boss) kekal ikut max_hp masing-masing.

const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")

var lulus: bool = true


class DropKira extends Node2D:
	var panggilan: int = 0
	var banyak: Array = []

	func trigger_drop(banyak_drop: int = 1) -> void:
		panggilan += 1
		banyak.append(banyak_drop)


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_mayat(dari_server: bool = false) -> Node2D:
	var mayat: Node2D = MAYAT_HUSK.instantiate()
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


func _jalan() -> void:
	# --- 1) Nilai scene MayatHusk ---
	var contoh: Node2D = MAYAT_HUSK.instantiate()
	_semak(int(contoh.get("jumlah_harvest")) == 3, "MayatHusk jumlah_harvest = 3")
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

	# --- 2) SP: 3 ketukan sah, ketukan ke-3 trigger_drop + hilang, ke-4 tiada kesan ---
	var mayat_sp := _buat_mayat()
	var kira_sp := _pasang_kira_drop(mayat_sp)
	await get_tree().process_frame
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
	mayat_sp.call("harvest")
	_semak(int(mayat_sp.call("baki_harvest")) == 0 and kira_sp.panggilan == 3,
		"SP: ketukan 4 tiada kesan (tiada trigger_drop tambahan)")
	await get_tree().process_frame
	_semak(not is_instance_valid(mayat_sp) or not mayat_sp.is_inside_tree(),
		"SP: mayat sudah dibuang selepas ketukan ke-3")
	await get_tree().process_frame

	# --- 3) MP server: server kira baki guna harvest_server ---
	var mayat_srv := _buat_mayat()
	var kira_srv := _pasang_kira_drop(mayat_srv)
	await get_tree().process_frame
	_semak(int(mayat_srv.call("baki_harvest")) == 3, "MP server: baki awal 3")
	mayat_srv.call("harvest_server")
	_semak(int(mayat_srv.call("baki_harvest")) == 2 and kira_srv.panggilan == 0
			and not mayat_srv.is_queued_for_deletion(),
		"MP server: ketukan 1 baki 3->2 (drop dikira server)")
	mayat_srv.call("harvest_server")
	_semak(int(mayat_srv.call("baki_harvest")) == 1 and kira_srv.panggilan == 0
			and not mayat_srv.is_queued_for_deletion(),
		"MP server: ketukan 2 baki 2->1")
	mayat_srv.call("harvest_server")
	_semak(int(mayat_srv.call("baki_harvest")) == 0 and kira_srv.panggilan == 0
			and mayat_srv.is_queued_for_deletion(),
		"MP server: ketukan 3 baki 1->0 dan mayat hilang")
	mayat_srv.call("harvest_server")
	_semak(int(mayat_srv.call("baki_harvest")) == 0 and kira_srv.panggilan == 0,
		"MP server: ketukan 4 tiada kesan")
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 4) MP klien: ikut set_baki_server, tidak harvest tempatan ---
	var mayat_klien := _buat_mayat(true)
	var kira_klien := _pasang_kira_drop(mayat_klien)
	await get_tree().process_frame
	_semak(int(mayat_klien.call("baki_harvest")) == 3, "MP klien: baki awal ikut scene = 3")
	mayat_klien.call("harvest")
	_semak(int(mayat_klien.call("baki_harvest")) == 3 and kira_klien.panggilan == 0,
		"MP klien: harvest() tempatan tidak tolak baki cermin")
	mayat_klien.call("set_baki_server", 2)
	_semak(int(mayat_klien.call("baki_harvest")) == 2,
		"MP klien: set_baki_server(2) ikut server")
	mayat_klien.call("harvest")
	_semak(int(mayat_klien.call("baki_harvest")) == 2 and kira_klien.panggilan == 0,
		"MP klien: ketukan tempatan masih tiada kesan selepas set_baki_server")
	mayat_klien.call("set_baki_server", 1)
	mayat_klien.call("set_baki_server", 0)
	_semak(int(mayat_klien.call("baki_harvest")) == 0,
		"MP klien: set_baki_server(0) habiskan baki cermin")
	mayat_klien.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 5) Varian husk: jumlah mayat ikut max_hp asal, bukan nilai scene ---
	var sebelum := _jumlah_mayat()
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", 4)
	husk.set("hp", 4)
	add_child(husk)
	husk.set_physics_process(false)
	husk.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	husk.call("_tinggalkan_mayat")
	await get_tree().process_frame
	var mayat_husk := _mayat_baru(sebelum)
	_semak(mayat_husk.size() == 1 and int((mayat_husk[0] as Node).call("baki_harvest")) == 4,
		"HuskLurker: mayat ikut max_hp asal (4)")
	for m in mayat_husk:
		(m as Node).queue_free()
	husk.queue_free()
	await get_tree().process_frame

	sebelum = _jumlah_mayat()
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("max_hp", 5)
	hp_raider_set(raider, 5)
	add_child(raider)
	raider.set("_dalam_teleport", false)
	raider.set_physics_process(false)
	raider.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	raider.call("_tinggalkan_mayat")
	await get_tree().process_frame
	var mayat_raider := _mayat_baru(sebelum)
	_semak(mayat_raider.size() == 1 and int((mayat_raider[0] as Node).call("baki_harvest")) == 5,
		"Raider: mayat ikut max_hp asal (5)")
	for m in mayat_raider:
		(m as Node).queue_free()
	raider.queue_free()
	await get_tree().process_frame

	sebelum = _jumlah_mayat()
	var bos: CharacterBody2D = BOS.instantiate()
	bos.set("max_hp", 7)
	bos.set("hp", 7)
	bos.set("respawn_time", 9999.0)
	add_child(bos)
	bos.set_physics_process(false)
	bos.set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	bos.call("_tinggalkan_mayat")
	await get_tree().process_frame
	var mayat_bos := _mayat_baru(sebelum)
	_semak(mayat_bos.size() == 1 and int((mayat_bos[0] as Node).call("baki_harvest")) == 7,
		"Boss husk: mayat ikut max_hp asal (7)")
	for m in mayat_bos:
		(m as Node).queue_free()
	bos.queue_free()
	await get_tree().process_frame

	print("LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)


func hp_raider_set(raider: CharacterBody2D, nilai: int) -> void:
	raider.set("hp", nilai)
