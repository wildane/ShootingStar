extends Node2D

# Ujian headless kesan visual gerudi Mining Ship ikut jenis drill:
#   - Drill biasa (tanpa Reinforced Drill): glow V dan alur biru.
#   - Reinforced Drill: glow V dan alur merah.
#   - Kesan hanya muncul semasa drill aktif dan menyentuh sasaran; hilang
#     bila drill mati atau tidak menyentuh apa-apa.
#   - Klien MP nampak warna yang sama daripada state server (upgrade + drill
#     hidup/menyentuh), tanpa logik lombong berasingan.
#   - Damage, julat dan kadar ketukan tidak berubah.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _merah(warna: Color) -> bool:
	return warna.r > 0.9 and warna.r > warna.g + 0.3 and warna.r > warna.b + 0.3


func _biru(warna: Color) -> bool:
	return warna.b > 0.9 and warna.b > warna.r + 0.3 and warna.g > warna.r


func _buat_kapal(ibu: Node2D, pos: Vector2, dari_server: bool = false) -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	if dari_server:
		kapal.set_meta("dari_server", true)
	ibu.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = pos
	if not dari_server:
		kapal.set("_dipandu", true)
	return kapal


func _buat_meteorit(ibu: Node2D, pos: Vector2) -> Node2D:
	var meteor: Node2D = METEORIT.instantiate()
	ibu.add_child(meteor)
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


func _pindah_meteorit(meteor: Node2D, pos: Vector2) -> void:
	meteor.global_position = pos
	meteor.set("global_center_position", pos)


func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _snapshot_mp(kapal: Node2D, upgrade_gerudi: int, hidup: bool, menyentuh: bool) -> Dictionary:
	return {
		"id": 501, "jenis": "kapal_lombong", "nama": "Uji",
		"x": kapal.global_position.x, "y": kapal.global_position.y,
		"rot": 0.0, "vx": 0.0, "vy": 0.0, "rv": 0.0,
		"penunggang": "", "pemilik": "2",
		"hp": float(kapal.get("hp_maks")), "hp_maks": float(kapal.get("hp_maks")),
		"tenaga": float(kapal.get("tenaga_maks")), "tenaga_maks": float(kapal.get("tenaga_maks")),
		"rosak": false, "baki_rosak": 0.0, "railgun_aktif": false,
		"alat_aktif": hidup, "alat_hidup": hidup, "alat_menyentuh": menyentuh,
		"warna": "", "warna_alur": "",
		"menara": [0.0, 0.0], "simpanan": [],
		"upgrade": {"gerudi": upgrade_gerudi},
	}


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjianVisualDrill"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = _buat_kapal(akar, Vector2.ZERO)
	await get_tree().process_frame
	var gerudi: Node2D = kapal.get("_gerudi")
	_semak(gerudi != null and is_instance_valid(gerudi), "w0: gerudi Mining Ship wujud")

	# Stat asas tidak berubah.
	var damage_mob_asas: int = int(kapal.call("_kerosakan_mob_berkesan"))
	_semak(absf(float(kapal.get("sela_lombong")) - 0.5) < 0.001
			and int(kapal.get("kerosakan_lombong")) == 1
			and int(kapal.get("kerosakan_mob")) == 3
			and absf(float(kapal.get("JEJARI_AOE_MOB")) - 56.0) < 0.001
			and damage_mob_asas == 3,
		"w1: kadar 0.5 s, damage lombong 1, damage mob 3, julat AOE 56 px kekal")

	# Drill biasa: kesan biru, tiada kesan bila drill mati.
	_semak(_biru(gerudi.get("warna")) and _biru(gerudi.get("warna_alur")),
		"w2: drill biasa guna kesan biru (%s, %s)"
		% [str(gerudi.get("warna")), str(gerudi.get("warna_alur"))])
	_semak((gerudi.call("glow_v") as Dictionary).is_empty(),
		"w3: drill mati tiada kesan glow")

	# Drill hidup tetapi tiada sasaran: glow biru kekal kelihatan.
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 1.0 / 60.0)
	_semak(bool(gerudi.get("hidup")) == false and bool(gerudi.get("menyala"))
			and not (gerudi.call("glow_v") as Dictionary).is_empty()
			and _biru(gerudi.get("warna")) and _biru(gerudi.get("warna_alur")),
		"w4: drill hidup tanpa sentuhan tunjuk glow biru")
	var meteor: Node2D = _buat_meteorit(akar, Vector2(0.0, -20.0))
	await get_tree().process_frame

	# Drill menyentuh meteorit: kesan biru muncul.
	_lombong(kapal, 1.0 / 60.0)
	var v_aktif: Dictionary = gerudi.call("glow_v")
	_semak(not v_aktif.is_empty() and bool(gerudi.get("hidup"))
			and bool(gerudi.get("menyentuh")) and _biru(gerudi.get("warna")),
		"w5: drill biasa menyentuh sasaran tunjuk kesan biru")

	# Berhenti menyentuh (meteorit jauh): glow biru kekal, gerudi berhenti.
	_pindah_meteorit(meteor, Vector2(0.0, -200.0))
	await get_tree().process_frame
	_lombong(kapal, 1.0 / 60.0)
	_semak(bool(gerudi.get("hidup")) == false and bool(gerudi.get("menyentuh")) == false
			and not (gerudi.call("glow_v") as Dictionary).is_empty()
			and _biru(gerudi.get("warna")),
		"w6: kesan biru kekal bila drill berhenti/tidak menyentuh")

	# Sambung sentuh semula: kesan biru muncul semula.
	_pindah_meteorit(meteor, Vector2(0.0, -20.0))
	await get_tree().process_frame
	_lombong(kapal, 1.0 / 60.0)
	_semak(not (gerudi.call("glow_v") as Dictionary).is_empty(),
		"w7: kesan biru muncul semula bila sentuh sasaran")

	# Pasang Reinforced Drill: kesan bertukar merah tanpa ubah stat.
	kapal.call("pasang_upgrade_gerudi")
	_semak(_merah(gerudi.get("warna")) and _merah(gerudi.get("warna_alur")),
		"w8: Reinforced Drill tukar glow V dan alur kepada merah (%s, %s)"
		% [str(gerudi.get("warna")), str(gerudi.get("warna_alur"))])
	_semak(not (gerudi.call("glow_v") as Dictionary).is_empty(),
		"w9: kesan merah kekal kelihatan semasa drill menyentuh sasaran")
	_semak(int(kapal.call("_kerosakan_mob_berkesan")) == damage_mob_asas
			and absf(float(kapal.get("sela_lombong")) - 0.5) < 0.001
			and int(kapal.get("kerosakan_mob")) == 3,
		"w10: warna merah tidak mengubah damage, julat atau kadar ketukan")

	# Berhenti menyentuh selepas upgrade: kesan merah hilang.
	_pindah_meteorit(meteor, Vector2(0.0, -200.0))
	await get_tree().process_frame
	_lombong(kapal, 1.0 / 60.0)
	_semak(bool(gerudi.get("hidup")) == false
			and not (gerudi.call("glow_v") as Dictionary).is_empty()
			and _merah(gerudi.get("warna")) and _merah(gerudi.get("warna_alur")),
		"w11: kesan merah kekal kelihatan bila drill berhenti/tidak menyentuh")

	# MP: cermin klien ikut state server, warna betul untuk kedua-dua jenis.
	var asal_aktif: bool = NetworkManager.aktif
	var asal_sedia: bool = NetworkManager.is_ready
	var asal_server: bool = NetworkManager.mod_server
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var kapal_mp: Node2D = _buat_kapal(akar, Vector2(200.0, 0.0), true)
	await get_tree().process_frame
	var gerudi_mp: Node2D = kapal_mp.get("_gerudi")

	kapal_mp.call("pakai_state_kapal_server", _snapshot_mp(kapal_mp, 0, true, true))
	await get_tree().process_frame
	_semak(bool(gerudi_mp.get("hidup")) and bool(gerudi_mp.get("menyentuh"))
			and not (gerudi_mp.call("glow_v") as Dictionary).is_empty()
			and _biru(gerudi_mp.get("warna")) and _biru(gerudi_mp.get("warna_alur")),
		"m1: klien MP nampak kesan biru drill biasa daripada state server")

	kapal_mp.call("pakai_state_kapal_server", _snapshot_mp(kapal_mp, 1, true, true))
	await get_tree().process_frame
	_semak(bool(gerudi_mp.get("hidup")) and bool(gerudi_mp.get("menyentuh"))
			and not (gerudi_mp.call("glow_v") as Dictionary).is_empty()
			and _merah(gerudi_mp.get("warna")) and _merah(gerudi_mp.get("warna_alur")),
		"m2: klien MP nampak kesan merah Reinforced Drill daripada state server")

	kapal_mp.call("pakai_state_kapal_server", _snapshot_mp(kapal_mp, 1, true, false))
	await get_tree().process_frame
	_semak(bool(gerudi_mp.get("hidup")) == false and bool(gerudi_mp.get("menyala"))
			and not (gerudi_mp.call("glow_v") as Dictionary).is_empty()
			and _merah(gerudi_mp.get("warna")) and _merah(gerudi_mp.get("warna_alur")),
		"m3: klien MP kekalkan glow merah bila drill hidup tapi tidak menyentuh")

	# State server hidup+menyentuh semula: kesan merah kembali (bukan biru).
	kapal_mp.call("pakai_state_kapal_server", _snapshot_mp(kapal_mp, 1, true, true))
	await get_tree().process_frame
	_semak(bool(gerudi_mp.get("hidup"))
			and not (gerudi_mp.call("glow_v") as Dictionary).is_empty()
			and _merah(gerudi_mp.get("warna")),
		"m4: klien MP hidupkan semula kesan merah ikut state server")

	# State server alat mati: kesan hilang.
	kapal_mp.call("pakai_state_kapal_server", _snapshot_mp(kapal_mp, 1, false, false))
	await get_tree().process_frame
	_semak(bool(gerudi_mp.get("hidup")) == false
			and (gerudi_mp.call("glow_v") as Dictionary).is_empty(),
		"m5: klien MP padam kesan bila server hantar drill mati")

	NetworkManager.aktif = asal_aktif
	NetworkManager.is_ready = asal_sedia
	NetworkManager.mod_server = asal_server
	kapal_mp.queue_free()
	kapal.queue_free()
	meteor.queue_free()
	akar.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
