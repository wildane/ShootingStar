extends Node2D

# Ujian perubahan Wildan:
#   d1 : gerudi upgrade memberi 3 damage kepada mob hidup setiap ketukan
#   d2 : kadar ketukan/melombong objek kekal (kerosakan_lombong 1, sela 0.5s)
#   h1 : husk, raider dan boss husk mati meninggalkan mayat (MayatMob); item
#        TIDAK terus masuk inventori pemain
#   h2 : mayat husk, raider dan boss boleh dilombong gerudi upgrade dan hasil
#        masuk inventori kapal, bukan inventori pemain

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOS := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _jumlah_item(inv: Node) -> int:
	var jumlah: int = 0
	for entri in inv.get("senarai_barang"):
		jumlah += int(entri.get("kuantiti", 0))
	return jumlah


func _jumlah_simpanan(kapal: Node) -> int:
	var jumlah: int = 0
	for entri in kapal.get("simpanan"):
		jumlah += int(entri.get("kuantiti", 0))
	return jumlah


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _mayat_sah() -> Array:
	var hasil: Array = []
	for m in get_tree().get_nodes_in_group("Mayat"):
		if m != null and is_instance_valid(m) and not (m as Node).is_queued_for_deletion():
			hasil.append(m)
	return hasil


func _buat_husk(pos: Vector2, max_hp: int) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	husk.set("max_hp", max_hp)
	add_child(husk)
	husk.global_position = pos
	husk.set("zona_batas", Rect2(-5000.0, -5000.0, 10000.0, 10000.0))
	husk.set("pintu_masuk", Vector2(0.0, 99999.0))
	husk.set("jarak_pintu", 1.0)
	husk.set("max_radius", 99999.0)
	husk.set("detection_radius", 0.0)
	husk.set("jarak_tembak", -1.0)
	husk.set("hp", max_hp)
	husk.set_physics_process(false)
	husk.set_process(false)
	return husk


func _buat_raider(pos: Vector2, max_hp: int) -> CharacterBody2D:
	var raider: CharacterBody2D = RAIDER.instantiate()
	raider.set("muncul_terus", true)
	raider.set("max_hp", max_hp)
	add_child(raider)
	raider.global_position = pos
	raider.set("zona_batas", Rect2(-5000.0, -5000.0, 10000.0, 10000.0))
	raider.set("pintu_masuk", Vector2(0.0, 99999.0))
	raider.set("jarak_pintu", 1.0)
	raider.set("max_radius", 99999.0)
	raider.set("detection_radius", 0.0)
	raider.set("jarak_tembak", -1.0)
	raider.set("hp", max_hp)
	raider.set("_dalam_teleport", false)
	raider.set_physics_process(false)
	raider.set_process(false)
	return raider


func _buat_bos(pos: Vector2, max_hp: int) -> CharacterBody2D:
	var bos: CharacterBody2D = BOS.instantiate()
	bos.set("max_hp", max_hp)
	bos.set("respawn_time", 9999.0)
	add_child(bos)
	bos.global_position = pos
	bos.set("hp", max_hp)
	bos.set_physics_process(false)
	bos.set_process(false)
	return bos


func _jalan() -> void:
	var inv := get_node("/root/InventoryManager")
	inv.senarai_barang = []

	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2.ZERO
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	kapal.call("pasang_upgrade_gerudi")
	await get_tree().process_frame

	# --- d1: damage mob = 3, kadar = 0.5 saat ---
	_semak(int(kapal.get("kerosakan_mob")) == 3
		and int(kapal.get("kerosakan_lombong")) == 1
		and absf(float(kapal.get("sela_lombong")) - 0.5) <= 0.001,
		"d0: damage mob 3, damage objek 1, selang ketukan 0.5 saat")
	var husk_uji: CharacterBody2D = _buat_husk(Vector2(0.0, -29.0), 10)
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(husk_uji.get("hp")) == 7,
		"d1: satu ketukan gerudi upgrade tolak 3 HP mob (HP 10 -> %d)" % int(husk_uji.get("hp")))
	_lombong(kapal, 0.2)
	_semak(int(husk_uji.get("hp")) == 7,
		"d1b: tiada ketukan tambahan sebelum 0.5 saat (HP %d)" % int(husk_uji.get("hp")))
	husk_uji.take_damage(7.0)
	await get_tree().process_frame
	husk_uji.global_position = Vector2(900.0, 900.0)

	# --- d2: objek lombong (meteorit) kekal 1 damage setiap ketukan ---
	for m in _mayat_sah():
		(m as Node2D).global_position = Vector2(1400.0, 1400.0)
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.set("direction", Vector2.ZERO)
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set("max_radius", 1000000.0)
	meteor.global_position = Vector2(0.0, -40.0)
	meteor.set("global_center_position", Vector2(0.0, -40.0))
	meteor.rotation = 0.0
	meteor.set_process(false)
	meteor.set_physics_process(false)
	var hp_meteor_awal: int = int(meteor.get("hp"))
	await get_tree().process_frame
	_lombong(kapal, 0.6)
	_semak(int(meteor.get("hp")) == hp_meteor_awal - 1,
		"d2: gerudi upgrade masih tolak 1 HP objek lombong setiap ketukan (%d -> %d)"
		% [hp_meteor_awal, int(meteor.get("hp"))])
	meteor.global_position = Vector2(1200.0, -1200.0)
	meteor.set("global_center_position", Vector2(1200.0, -1200.0))
	await get_tree().process_frame

	# --- h1: husk, raider dan boss husk mati -> mayat, tiada item terus ---
	# Setiap mob dicipta seorang demi seorang dekat gerudi supaya tiada mob
	# lain mengganggu sasaran gerudi.
	var mayat_jenis: Dictionary = {}
	for nama in ["husk", "raider", "boss"]:
		var mob: Node2D
		if nama == "husk":
			mob = _buat_husk(Vector2(0.0, -29.0), 3)
		elif nama == "raider":
			mob = _buat_raider(Vector2(0.0, -29.0), 3)
		else:
			mob = _buat_bos(Vector2(0.0, -29.0), 3)
		mob.global_position = Vector2(0.0, -29.0)
		await get_tree().process_frame
		await get_tree().process_frame
		var mayat_sebelum: int = _mayat_sah().size()
		var item_sebelum: int = _jumlah_item(inv)
		# Satu ketukan gerudi upgrade: damage 3 habiskan HP 3.
		_lombong(kapal, 0.6)
		await get_tree().process_frame
		var mati: bool = bool(mob.get("sedang_mati")) if "sedang_mati" in mob else true
		var mayat_baharu: Array = []
		for m in _mayat_sah():
			if m != null and (m as Node).get_parent() == self:
				mayat_baharu.append(m)
		_semak(mati and _mayat_sah().size() == mayat_sebelum + 1,
			"h1-%s: mati meninggalkan 1 mayat (%s)" % [nama, str(mati)])
		_semak(_jumlah_item(inv) == item_sebelum,
			"h1-%s: tiada item terus masuk inventori pemain (%d -> %d)"
			% [nama, item_sebelum, _jumlah_item(inv)])
		var mayat_mob: Node2D = null
		for m in mayat_baharu:
			if m is Node2D and (m as Node).has_method("baki_harvest") \
					and int((m as Node).call("baki_harvest")) > 0:
				mayat_mob = m as Node2D
				break
		_semak(mayat_mob != null and mayat_mob.is_in_group("Mayat")
			and mayat_mob.has_node("DropComponent"),
			"h1-%s: mayat sah dan ada DropComponent" % nama)
		if mayat_mob != null:
			mayat_jenis[nama] = mayat_mob
			mayat_mob.global_position = Vector2(1400.0, 1400.0)
		mob.global_position = Vector2(900.0, 900.0)
		await get_tree().process_frame

	# --- h2: mayat husk/raider/boss boleh dilombong ke inventori kapal ---
	for nama in ["husk", "raider", "boss"]:
		if not mayat_jenis.has(nama):
			_semak(false, "h2-%s: mayat tiada untuk diuji" % nama)
			continue
		var mayat: Node2D = mayat_jenis[nama]
		if not is_instance_valid(mayat):
			_semak(false, "h2-%s: mayat tidak sah" % nama)
			continue
		var baki_awal: int = int(mayat.call("baki_harvest"))
		var kapal_awal: int = _jumlah_simpanan(kapal)
		var pemain_awal: int = _jumlah_item(inv)
		mayat.global_position = Vector2(0.0, -28.0)
		await get_tree().process_frame
		_lombong(kapal, 0.6)
		_semak(int(mayat.call("baki_harvest")) == baki_awal - 1
			and _jumlah_simpanan(kapal) == kapal_awal + 1
			and _jumlah_item(inv) == pemain_awal,
			"h2-%s: lombong mayat -> +1 item inventori kapal (%d -> %d), pemain kekal (%d)"
			% [nama, kapal_awal, _jumlah_simpanan(kapal), _jumlah_item(inv)])
		mayat.global_position = Vector2(1400.0, 1400.0)
		await get_tree().process_frame

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
