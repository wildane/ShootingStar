extends Node2D

## Ujian sempadan TheAquaHusk (SP & MP):
## - Gelap dan bumbung guna sempadan yang sama: mula tepat di mulut pintu
##   masuk (bawah 756) dan tepi kiri/kanan ikut lantai bawah bumbung, jadi
##   pemain di luar dinding tidak gelap.
## - Pemain berjalan kaki masih boleh masuk ke kawasan gelap.
## - Kapal (SpaceshipActual & MiningShipActual) disekat daripada menyeberangi
##   sempadan masuk kawasan TheAquaHusk, SP dan MP.
## - Server MP menolak kapal_pos yang cuba masuk, tetapi terima gerakan luar.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MINING := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const POS_AREA := Vector2(-312.0, -992.0)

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


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_pemain(pos: Vector2) -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PemainSempadan"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteBase"
	pemain.add_child(sprite)
	var kamera := Camera2D.new()
	kamera.name = "Camera2D"
	kamera.zoom = Vector2(0.4, 0.4)
	pemain.add_child(kamera)
	add_child(pemain)
	kamera.make_current()
	pemain.global_position = pos
	return pemain


func _buat_kapal(scene: PackedScene, pos: Vector2) -> Node2D:
	var kapal := scene.instantiate() as Node2D
	add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = pos
	return kapal


func _tolak_masuk(kapal: Node2D, kaw: Node, langkah: int) -> Dictionary:
	var pos_awal: Vector2 = kapal.global_position
	for i in langkah:
		await get_tree().physics_frame
		kapal.call("_gerak_kapal", Vector2(0.0, -6.0))
	var pos_akhir: Vector2 = kapal.global_position
	return {
		"bergerak": pos_awal.y - pos_akhir.y,
		"y": pos_akhir.y - POS_AREA.y,
		"dalam": bool(kaw.call("dalam_kawasan", pos_akhir)),
	}


func _uji_server(kaw: Node) -> void:
	var email := "aqua.kapal@shootingstar.test"
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiKapal"
	add_child(dunia)
	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws := WsPalsu.new()
	var klien := {
		"email": email, "dalam_kapal": true, "kapal_id": 77,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"pos": POS_AREA + Vector2(276.0, 800.0), "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {}, "tool_weapon_dura": {}, "tool_weapon_uid": {},
		"equip_rev": 0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	var k: Dictionary = srv.call("_kapal_norm", {
		"jenis": "kapal_kecil", "nama": "KapalSempadan", "pemilik": email,
		"x": POS_AREA.x + 276.0, "y": POS_AREA.y + 800.0, "rot": 0.0,
		"hp": 50.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
		"penunggang": 1, "upgrade": {}, "simpanan": [],
	}, 77)
	srv.set("_kapal", {77: k})
	await get_tree().process_frame
	# Cubaan kapal masuk melepasi sempadan (bawah 756) -> server tolak.
	srv.call("_kapal_pos", 1, {"id": 77, "x": POS_AREA.x + 276.0,
		"y": POS_AREA.y + 755.0, "rot": 0.0, "vx": 0.0, "vy": -120.0,
		"rv": 0.0, "bergerak": true})
	var k_tolak: Dictionary = (srv.get("_kapal") as Dictionary)[77]
	_semak(absf(float(k_tolak["y"]) - (POS_AREA.y + 800.0)) <= 0.01,
		"SK1: Server MP tolak kapal_pos yang cuba masuk kawasan TheAquaHusk")
	# Gerakan di luar sempadan diterima seperti biasa.
	srv.call("_kapal_pos", 1, {"id": 77, "x": POS_AREA.x + 276.0,
		"y": POS_AREA.y + 850.0, "rot": 0.0, "vx": 0.0, "vy": 120.0,
		"rv": 0.0, "bergerak": true})
	var k_terima: Dictionary = (srv.get("_kapal") as Dictionary)[77]
	_semak(absf(float(k_terima["y"]) - (POS_AREA.y + 850.0)) <= 0.01,
		"SK2: Server MP terima gerakan kapal di luar sempadan")
	_semak(SuluhanRef.server_kapal_boleh(srv, POS_AREA + Vector2(276.0, 757.0)) \
			and not SuluhanRef.server_kapal_boleh(srv, POS_AREA + Vector2(276.0, 755.0)),
		"SK3: Semakan kapal server guna sempadan yang sama dengan kawasan gelap")
	srv.queue_free()


func _jalan() -> void:
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)

	# Sempadan gelap: mula di mulut pintu masuk, tepi ikut lantai bawah bumbung.
	_semak(bool(luas.call("dalam_kawasan", POS_AREA + Vector2(276.0, 755.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(276.0, 757.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-70.0, 700.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(610.0, 700.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-49.0, 100.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(601.0, 100.0))),
		"K1: Sempadan gelap mula di mulut pintu masuk; luar dinding kiri/kanan tidak gelap")

	# Pemain berjalan kaki masih boleh masuk; bumbung dan gelap aktif serentak.
	var bumbung := luas.get_node_or_null("Bumbung") as Sprite2D
	var pemain := _buat_pemain(POS_AREA + Vector2(276.0, 757.0))
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(bool(bumbung.visible) and not bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and luas.get("kanvas_gelap").visible == false,
		"K2: Pemain 1 px di luar mulut pintu masuk nampak bumbung dan belum gelap")
	pemain.global_position = POS_AREA + Vector2(276.0, 755.0)
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and not bumbung.visible and luas.get("kanvas_gelap").visible \
			and luas.get("penutup_luar").visible \
			and bool(luas.get("dalam_kawasan_semasa")),
		"K3: Pemain lepas mulut pintu masuk -> gelap dan bumbung hilang serentak")
	pemain.queue_free()
	await get_tree().process_frame

	# Kapal SP (Spaceship kecil) tidak boleh melepasi garisan sempadan.
	var kapal := _buat_kapal(SHIP, POS_AREA + Vector2(276.0, 900.0))
	await get_tree().process_frame
	var hasil_kecil: Dictionary = await _tolak_masuk(kapal, luas, 40)
	_semak(float(hasil_kecil["bergerak"]) > 100.0 \
			and float(hasil_kecil["y"]) >= 755.5 and float(hasil_kecil["y"]) < 762.0 \
			and not bool(hasil_kecil["dalam"]),
		"K4: Kapal SP bergerak naik lalu berhenti di garisan sempadan TheAquaHusk (y=%.1f)" % float(hasil_kecil["y"]))
	kapal.queue_free()
	await get_tree().process_frame

	# Kapal lombong kongsi logik yang sama.
	var kapal_lombong := _buat_kapal(MINING, POS_AREA + Vector2(276.0, 900.0))
	await get_tree().process_frame
	var hasil_lombong: Dictionary = await _tolak_masuk(kapal_lombong, luas, 40)
	_semak(float(hasil_lombong["bergerak"]) > 100.0 \
			and float(hasil_lombong["y"]) >= 755.5 and float(hasil_lombong["y"]) < 762.0 \
			and not bool(hasil_lombong["dalam"]),
		"K5: Kapal lombong SP juga berhenti di garisan sempadan (y=%.1f)" % float(hasil_lombong["y"]))
	kapal_lombong.queue_free()
	await get_tree().process_frame

	# Sempadan SP/Mp yang sama: pemain berjalan kaki kekal boleh masuk.
	_semak(KAWASAN_SCRIPT.KAWASAN_GELAP_LOKAL.is_equal_approx(Rect2(-48.0, -330.0, 648.0, 1086.0)) \
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(276.0, 700.0))),
		"K6: Sempadan gelap sama untuk gelap, bumbung dan kapal; pemain berjalan kaki masih masuk")

	await _uji_server(luas)

	luas.queue_free()
	await get_tree().process_frame
	print("HASIL_KAPAL_SEMPADAN=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
