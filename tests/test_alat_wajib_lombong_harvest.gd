extends Node

## Ujian headless alat vs tangan kosong untuk mine dan harvest (SP):
## - tangan kosong boleh mine meteorit dan harvest mayat;
## - Drill sahaja (Left Hand): mine jalan, harvest guna tangan kosong kanan;
## - Pickaxe sahaja (Right Hand): harvest jalan, mine guna tangan kosong kiri;
## - Pickaxe + Gun (kedua tangan penuh): mine tidak dibenarkan;
## - Drill + Gun (kedua tangan penuh): harvest tidak dibenarkan;
## - kedua-dua alat ada: mine dan harvest dua-dua guna alat.

const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const MAYAT := preload("res://scene/Mob/MayatHusk.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const ID_GERUDI := "item_0045"
const ID_KAPAK := "item_0044"
const ID_GUN := "item_0043"

var lulus: bool = true

func _ready() -> void:
	NetworkManager.aktif = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _buat_pemain() -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PlayerUji"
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
	pemain.global_position = Vector2.ZERO
	return pemain

func _buat_meteorit(pos: Vector2) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	meteor.global_position = pos
	meteor.set("speed", 0.0)
	meteor.set("rotation_speed", 0.0)
	meteor.set_physics_process(false)
	meteor.set_process(false)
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

func _sentuh_meteorit(meteor: Node2D, pemain: Node2D) -> void:
	meteor.set("_pemain_sentuh", pemain)
	meteor.call("_kemas_kini_lombong_pemain")
	meteor.set_physics_process(false)

func _sentuh_mayat(mayat: Node2D) -> void:
	mayat.call("_kemas_kini_pemain_harvest")

func _kosongkan_slot(pemain: Node2D) -> void:
	EquipSenjataRef.set_slot_items(pemain, {})

func _jalan() -> void:
	# Semakan asas helper kongsi.
	var dummy := Node2D.new()
	EquipSenjataRef.set_slot_items(dummy, {})
	_semak(EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == ""
			and EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == ""
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest"),
		"A1: tangan kosong tiada alat tetapi boleh mine/harvest")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_GERUDI})
	_semak(EquipSenjataRef.tangan_untuk_aksi(dummy, "lombong") == "left_hand"
			and EquipSenjataRef.ada_alat_untuk_aksi(dummy, "lombong")
			and not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "harvest")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest"),
		"A2: Drill kiri sah untuk lombong; harvest guna tangan kosong kanan")
	EquipSenjataRef.set_slot_items(dummy, {"right_hand": ID_KAPAK})
	_semak(EquipSenjataRef.tangan_untuk_aksi(dummy, "harvest") == "right_hand"
			and EquipSenjataRef.ada_alat_untuk_aksi(dummy, "harvest")
			and not EquipSenjataRef.ada_alat_untuk_aksi(dummy, "lombong")
			and EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong"),
		"A3: Pickaxe kanan sah untuk harvest; mine guna tangan kosong kiri")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_KAPAK, "right_hand": ID_GUN})
	_semak(not EquipSenjataRef.boleh_aksi_tangan(dummy, "lombong"),
		"A4: Pickaxe + Gun (tangan penuh) tak boleh mine")
	EquipSenjataRef.set_slot_items(dummy, {"left_hand": ID_GERUDI, "right_hand": ID_GUN})
	_semak(not EquipSenjataRef.boleh_aksi_tangan(dummy, "harvest"),
		"A5: Drill + Gun (tangan penuh) tak boleh harvest")
	dummy.queue_free()

	# 1. Tangan kosong: mine dan harvest jalan.
	var pemain := _buat_pemain()
	_kosongkan_slot(pemain)
	var meteor := _buat_meteorit(Vector2(0.0, -40.0))
	_sentuh_meteorit(meteor, pemain)
	var mayat := _buat_mayat(Vector2(0.0, -20.0))
	_sentuh_mayat(mayat)
	_semak(int(meteor.get("hp")) == 8 and int(meteor.get("jumlah_dilombong")) == 1
			and pemain.has_meta("batu_lombong_aktif"),
		"B1: tangan kosong melombong meteorit (HP 10 -> 8)")
	_semak(int(mayat.call("baki_harvest")) == 1
			and pemain.has_meta("mayat_harvest_aktif"),
		"B2: tangan kosong harvest mayat (baki 2 -> 1)")
	meteor.queue_free()
	mayat.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	# 2. Drill sahaja (Left Hand): mine guna Drill, harvest guna tangan kosong.
	pemain = _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI})
	meteor = _buat_meteorit(Vector2(0.0, -40.0))
	_sentuh_meteorit(meteor, pemain)
	mayat = _buat_mayat(Vector2(0.0, -20.0))
	_sentuh_mayat(mayat)
	_semak(int(meteor.get("hp")) == 8 and int(meteor.get("jumlah_dilombong")) == 1
			and bool(meteor.get("is_being_mined"))
			and pemain.get_meta("batu_lombong_aktif", null) == meteor,
		"C1: Drill dalam Left Hand melombong meteorit (HP 10 -> 8)")
	_semak(int(mayat.call("baki_harvest")) == 1
			and pemain.get_meta("mayat_harvest_aktif", null) == mayat
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") == "",
		"C2: Drill sahaja tidak menjadi alat harvest; tangan kosong kanan harvest mayat")
	meteor.queue_free()
	mayat.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	# 3. Pickaxe sahaja (Right Hand): harvest guna Pickaxe, mine guna tangan kosong.
	pemain = _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {"right_hand": ID_KAPAK})
	meteor = _buat_meteorit(Vector2(0.0, -40.0))
	_sentuh_meteorit(meteor, pemain)
	mayat = _buat_mayat(Vector2(0.0, -20.0))
	_sentuh_mayat(mayat)
	_semak(int(meteor.get("hp")) == 8 and int(meteor.get("jumlah_dilombong")) == 1
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "lombong") == "",
		"D1: Pickaxe tidak menjadi alat mine; tangan kosong kiri mine meteorit (HP 10 -> 8)")
	_semak(int(mayat.call("baki_harvest")) == 1
			and pemain.get_meta("mayat_harvest_aktif", null) == mayat
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") == "right_hand",
		"D2: Pickaxe dalam Right Hand harvest mayat (baki 2 -> 1)")
	meteor.queue_free()
	mayat.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	# 4. Pickaxe + Gun: tangan penuh, mine tidak dibenarkan.
	pemain = _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_KAPAK, "right_hand": ID_GUN})
	meteor = _buat_meteorit(Vector2(0.0, -40.0))
	_sentuh_meteorit(meteor, pemain)
	_semak(int(meteor.get("hp")) == 10 and int(meteor.get("jumlah_dilombong")) == 0
			and not pemain.has_meta("batu_lombong_aktif"),
		"D3: Pickaxe + Gun (tangan penuh) tidak boleh mine meteorit")
	meteor.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	# 5. Drill + Gun: tangan penuh, harvest tidak dibenarkan.
	pemain = _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI, "right_hand": ID_GUN})
	mayat = _buat_mayat(Vector2(0.0, -20.0))
	_sentuh_mayat(mayat)
	_semak(int(mayat.call("baki_harvest")) == 2
			and not pemain.has_meta("mayat_harvest_aktif"),
		"D4: Drill + Gun (tangan penuh) tidak boleh harvest mayat")
	mayat.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	# 6. Kedua-dua alat ada: mine dan harvest dua-dua guna alat.
	pemain = _buat_pemain()
	EquipSenjataRef.set_slot_items(pemain, {"left_hand": ID_GERUDI, "right_hand": ID_KAPAK})
	meteor = _buat_meteorit(Vector2(0.0, -40.0))
	_sentuh_meteorit(meteor, pemain)
	mayat = _buat_mayat(Vector2(0.0, -20.0))
	_sentuh_mayat(mayat)
	_semak(int(meteor.get("hp")) == 8 and EquipSenjataRef.tangan_untuk_aksi(pemain, "lombong") == "left_hand",
		"E1: Drill + Pickaxe: meteorit dilombong guna Drill (HP 10 -> 8)")
	_semak(int(mayat.call("baki_harvest")) == 1
			and EquipSenjataRef.tangan_untuk_aksi(pemain, "harvest") == "right_hand",
		"E2: Drill + Pickaxe: mayat di-harvest guna Pickaxe (baki 2 -> 1)")
	meteor.queue_free()
	mayat.queue_free()
	pemain.remove_from_group("Player")
	pemain.queue_free()

	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
