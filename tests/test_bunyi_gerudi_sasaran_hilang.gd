extends Node2D

# Ujian bug bunyi/animasi gerudi Mining Ship bila sasaran hilang:
#   b1 : ikan sah dalam julat -> gerudi hidup + gelung bunyi main
#   b2 : ikan lari keluar julat -> animasi + gelung bunyi berhenti serta-merta
#   b3 : ikan masuk julat semula -> gerudi + bunyi main balik
#   b4 : cermin MP set_keadaan_lombong(hidup, menyentuh) ikut peraturan sama
#   b5 : server _tick_lombong_kapal hantar perubahan alat_menyentuh serta-merta

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const PIRANHA := preload("res://scene/Mob/Piranha/Piranha.tscn")


class ServerUji:
	extends "res://server/server_kapal.gd"
	var hantar_count: int = 0

	func _ready() -> void:
		pass

	func _hantar_kapal() -> void:
		hantar_count += 1

	func _simpan_kapal() -> void:
		pass


var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_ikan(pos: Vector2) -> Node2D:
	var ikan: Node2D = PIRANHA.instantiate()
	add_child(ikan)
	ikan.global_position = pos
	ikan.set_physics_process(false)
	ikan.set_process(false)
	var hc: Node = ikan.get_node_or_null("HealthComponent")
	if hc != null:
		if "max_hp" in hc:
			hc.set("max_hp", 100)
		if "hp" in hc:
			hc.set("hp", 100)
	return ikan


func _jalan() -> void:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	add_child(kapal)
	kapal.global_position = Vector2(100.0, 100.0)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.set("_dipandu", true)
	kapal.call("pasang_upgrade_gerudi")
	kapal.set("_alat_aktif", true)
	await get_tree().process_frame

	var gerudi: Node2D = kapal.get("_gerudi")
	var kunci := "kapal_lombong_%d" % kapal.get_instance_id()
	var ikan := _buat_ikan(Vector2(100.0, 81.0))
	await get_tree().process_frame

	# b1: sasaran sah -> animasi dan bunyi main.
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(bool(gerudi.get("hidup")) and bool(gerudi.get("menyentuh"))
			and Sfx.gelung_aktif(kunci),
		"b1: ikan dalam julat -> gerudi hidup dan gelung bunyi main")

	# b2: ikan lari jauh -> berhenti serta-merta tanpa tempoh grace.
	ikan.global_position = Vector2(600.0, 600.0)
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(not bool(gerudi.get("hidup")) and not bool(gerudi.get("menyentuh"))
			and not Sfx.gelung_aktif(kunci)
			and (kapal.get("_badan") as Node2D).position == Vector2.ZERO,
		"b2: ikan keluar julat -> animasi dan gelung bunyi gerudi berhenti serta-merta")
	_semak(bool(kapal.get("_tembus_aktif")),
		"b2b: Mining Tool masih hidup mengekalkan peraturan tembus objek lombong")

	# b3: ikan masuk julat semula -> main balik.
	ikan.global_position = Vector2(100.0, 81.0)
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	_semak(bool(gerudi.get("hidup")) and bool(gerudi.get("menyentuh"))
			and Sfx.gelung_aktif(kunci),
		"b3: ikan masuk julat semula -> gerudi dan gelung bunyi main balik")

	# b4: cermin MP guna peraturan yang sama.
	kapal.call("set_keadaan_lombong", true, true)
	_semak(bool(gerudi.get("hidup")) and bool(gerudi.get("menyentuh"))
			and Sfx.gelung_aktif(kunci),
		"b4: cermin MP sentuh sah -> animasi dan bunyi main")
	kapal.call("set_keadaan_lombong", true, false)
	_semak(not bool(gerudi.get("hidup")) and not bool(gerudi.get("menyentuh"))
			and not Sfx.gelung_aktif(kunci),
		"b4b: cermin MP tiada sentuhan -> animasi dan bunyi berhenti serta-merta")
	kapal.call("set_keadaan_lombong", true, true)
	_semak(bool(gerudi.get("hidup")) and Sfx.gelung_aktif(kunci),
		"b4c: cermin MP sentuh semula -> animasi dan bunyi main balik")
	kapal.call("set_keadaan_lombong", false, false)
	_semak(not bool(gerudi.get("hidup")) and not Sfx.gelung_aktif(kunci),
		"b4d: cermin MP alat dimatikan -> animasi dan bunyi berhenti")

	# b5: server hantar perubahan alat_menyentuh serta-merta bila sasaran hilang.
	var srv := ServerUji.new()
	add_child(srv)
	var k := {
		"id": 90, "jenis": "kapal_lombong", "x": 100.0, "y": 100.0, "rot": 0.0,
		"upgrade": {"gerudi": 1}, "alat_aktif": true,
		"alat_menyentuh": false, "masa_lombong": 0.0,
	}
	ikan.global_position = Vector2(100.0, 81.0)
	await get_tree().process_frame
	srv.call("_tick_lombong_kapal", k, 1.0 / 60.0, 1)
	_semak(bool(k.get("alat_menyentuh")) and int(srv.hantar_count) == 1,
		"b5: server tanda menyentuh dan hantar snapshot bila sasaran masuk julat")
	ikan.global_position = Vector2(600.0, 600.0)
	srv.call("_tick_lombong_kapal", k, 1.0 / 60.0, 1)
	_semak(not bool(k.get("alat_menyentuh")) and float(k.get("masa_lombong")) == 0.0
			and int(srv.hantar_count) == 2,
		"b5b: server hantar snapshot serta-merta bila sasaran keluar julat")
	ikan.global_position = Vector2(100.0, 81.0)
	srv.call("_tick_lombong_kapal", k, 1.0 / 60.0, 1)
	_semak(bool(k.get("alat_menyentuh")) and int(srv.hantar_count) == 3,
		"b5c: server hidupkan semula dan hantar snapshot bila sasaran kembali")

	srv.queue_free()
	kapal.queue_free()
	ikan.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
