extends Node2D

## Ujian headless perubahan Husk:
## - Husk melekat pada dinding/bangunan/Gate (layer 2) dan batu (layer 8).
## - Husk yang sampai ke dinding kekal pegun di situ, tidak merayap.
## - Tembak hanya bila player dalam julat; bila jauh berhenti tembak dan
##   husk tetap pegun di dinding.
## - Tiada dinding dekat: bergerak perlahan ke dinding terdekat lalu melekat.
## - Cermin MP (dari_server) tidak menjalankan AI/tembakan tempatan.

const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")

var lulus: bool = true
var _bil_lendir: int = 0


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _on_anak_masuk(nod: Node) -> void:
	if nod == null:
		return
	var skrip = nod.get_script()
	if skrip != null and str(skrip.resource_path).ends_with("/HuskLurker/lendir.gd"):
		_bil_lendir += 1


func _buat_dinding(ibu: Node2D, pos: Vector2, saiz: Vector2, lapisan: int) -> StaticBody2D:
	var badan := StaticBody2D.new()
	badan.name = "DindingUji"
	badan.collision_layer = lapisan
	badan.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	badan.add_child(bentuk)
	ibu.add_child(badan)
	badan.global_position = pos
	return badan


func _buat_pemain(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.collision_layer = 1
	pemain.collision_mask = 0
	pemain.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var bentuk := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	bentuk.shape = kapsul
	pemain.add_child(bentuk)
	ibu.add_child(pemain)
	pemain.global_position = pos
	pemain.set_physics_process(false)
	return pemain


func _jarak_ke_segi(titik: Vector2, pusat: Vector2, saiz: Vector2) -> float:
	var setengah: Vector2 = saiz * 0.5
	var dx: float = maxf(absf(titik.x - pusat.x) - setengah.x, 0.0)
	var dy: float = maxf(absf(titik.y - pusat.y) - setengah.y, 0.0)
	if dx > 0.0 or dy > 0.0:
		return sqrt(dx * dx + dy * dy)
	return absf(minf(setengah.x - absf(titik.x - pusat.x), setengah.y - absf(titik.y - pusat.y)))


func _buat_husk(ibu: Node2D, pos: Vector2) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	ibu.add_child(husk)
	husk.global_position = pos
	husk.zona_batas = Rect2(-9000.0, -9000.0, 18000.0, 18000.0)
	husk.pintu_masuk = Vector2(0.0, 99999.0)
	husk.jarak_pintu = 1.0
	husk.max_radius = 99999.0
	husk.detection_radius = 220.0
	husk.jarak_tembak = 150.0
	husk.cooldown_tembak = 0.15
	return husk


func _jalan() -> void:
	if get_tree().current_scene != null:
		get_tree().current_scene.child_entered_tree.connect(_on_anak_masuk)
	var akar := Node2D.new()
	akar.name = "AkarUji"
	add_child(akar)
	await get_tree().physics_frame

	# --- 1) Melekat dan menjalar perlahan pada dinding (termasuk layer bangunan/Gate) ---
	# Dinding di x=200 (muka kiri x=184), lapisan 3 = player|wall seperti bangunan/Gate.
	var dinding: StaticBody2D = _buat_dinding(akar, Vector2(200.0, 0.0), Vector2(32.0, 400.0), 3)
	var pemain: CharacterBody2D = _buat_pemain(akar, Vector2(-900.0, 0.0))
	var husk: CharacterBody2D = _buat_husk(akar, Vector2(160.0, 0.0))
	var muka_kiri: float = 184.0
	var melekat: bool = false
	for i in 300:
		await get_tree().physics_frame
		if bool(husk.get("melekat_dinding")):
			melekat = true
			break
	_semak(melekat, "Husk melekat pada dinding selepas merapati")
	var jarak_muka: float = absf(husk.global_position.x - muka_kiri)
	_semak(melekat and jarak_muka <= 14.5 and jarak_muka >= 7.0,
		"Husk melekat pada permukaan tanpa terapung/tertanam (jarak pusat %.2f px)" % jarak_muka)

	# Beri masa pegun, kemudian ukur 2 saat: husk mesti kekal diam di dinding.
	for i in 20:
		await get_tree().physics_frame
	var pos_mula: Vector2 = husk.global_position
	var kekal_lekat: bool = true
	var max_jarak_muka: float = 0.0
	for i in 120:
		await get_tree().physics_frame
		if not bool(husk.get("melekat_dinding")):
			kekal_lekat = false
		max_jarak_muka = maxf(max_jarak_muka, absf(husk.global_position.x - muka_kiri))
	var pos_akhir: Vector2 = husk.global_position
	var jarak_jalar: float = pos_mula.distance_to(pos_akhir)
	_semak(kekal_lekat and max_jarak_muka <= 14.5,
		"Husk kekal melekat sepanjang ujian (jarak maks %.2f px)" % max_jarak_muka)
	_semak(jarak_jalar <= 0.5,
		"Husk kekal pegun pada dinding, tidak merayap (%.2f px dalam 2 saat)" % jarak_jalar)
	_semak(float(husk.get("crawl_speed")) < float(husk.get("wander_speed"))
			and float(husk.get("crawl_speed")) < float(husk.get("chase_speed")),
		"Nilai crawl_speed kekal lebih perlahan daripada wander/chase (%.1f px/s)" % float(husk.get("crawl_speed")))

	# --- 2) Tembak dalam julat sambil melekat; berhenti bila player jauh ---
	pemain.global_position = husk.global_position + Vector2(-70.0, 0.0)
	_bil_lendir = 0
	var lekat_semasa_tembak: bool = true
	for i in 90:
		await get_tree().physics_frame
		pemain.global_position = husk.global_position + Vector2(-70.0, 0.0)
		if not bool(husk.get("melekat_dinding")):
			lekat_semasa_tembak = false
	_semak(_bil_lendir >= 1, "Husk tembak lendir bila player dalam julat (%d tembakan)" % _bil_lendir)
	_semak(lekat_semasa_tembak and absf(husk.global_position.x - muka_kiri) <= 14.5,
		"Husk kekal melekat pada dinding semasa menembak")

	# Player jauh/keluar julat: tiada tembakan baharu, husk kekal pegun.
	pemain.global_position = husk.global_position + Vector2(-500.0, 0.0)
	for i in 30:
		await get_tree().physics_frame
	var bil_sebelum_jauh: int = _bil_lendir
	var pos_jauh_mula: Vector2 = husk.global_position
	var lekat_semasa_jauh: bool = true
	for i in 90:
		await get_tree().physics_frame
		if not bool(husk.get("melekat_dinding")):
			lekat_semasa_jauh = false
	var gerak_jauh: float = pos_jauh_mula.distance_to(husk.global_position)
	_semak(_bil_lendir == bil_sebelum_jauh,
		"Husk berhenti tembak bila player jauh (%d -> %d)" % [bil_sebelum_jauh, _bil_lendir])
	_semak(lekat_semasa_jauh and absf(husk.global_position.x - muka_kiri) <= 14.5
			and gerak_jauh <= 0.5,
		"Husk kekal pegun pada dinding bila player jauh (gerak %.2f px)" % gerak_jauh)

	# --- 3) Tiada dinding dekat: gerak perlahan ke dinding terdekat (batu layer 8) ---
	pemain.queue_free()
	husk.queue_free()
	dinding.queue_free()
	await get_tree().physics_frame
	var batu: StaticBody2D = _buat_dinding(akar, Vector2(1600.0, 0.0), Vector2(24.0, 400.0), 8)
	var muka_batu: float = 1588.0
	var husk2: CharacterBody2D = _buat_husk(akar, Vector2(1540.0, 0.0))
	for i in 45:
		await get_tree().physics_frame
	var gerak_awal: float = float(husk2.global_position.x - 1540.0)
	_semak(not bool(husk2.get("melekat_dinding")) and gerak_awal > 4.0 and gerak_awal < 16.0,
		"Husk bergerak perlahan ke dinding terdekat sebelum melekat (gerak %.2f px)" % gerak_awal)
	var melekat_batu: bool = false
	for i in 300:
		await get_tree().physics_frame
		if bool(husk2.get("melekat_dinding")):
			melekat_batu = true
			break
	var jarak_batu: float = absf(husk2.global_position.x - muka_batu)
	_semak(melekat_batu and jarak_batu <= 14.5 and jarak_batu >= 7.0,
		"Husk melekat pada batu (layer 8) selepas merapati (jarak %.2f px)" % jarak_batu)
	husk2.queue_free()
	batu.queue_free()
	await get_tree().physics_frame

	# --- 3b) Kekal pegun pada obstacle pejal tanpa terlepas ---
	var saiz_kiub := Vector2(64.0, 64.0)
	var pusat_kiub := Vector2(2600.0, 0.0)
	var kiub: StaticBody2D = _buat_dinding(akar, pusat_kiub, saiz_kiub, 8)
	var husk3: CharacterBody2D = _buat_husk(akar, Vector2(2535.0, 0.0))
	var lekat_kiub: bool = false
	for i in 300:
		await get_tree().physics_frame
		if bool(husk3.get("melekat_dinding")):
			lekat_kiub = true
			break
	var lekat_sudut: bool = lekat_kiub
	var max_jauh_kiub: float = 0.0
	var pos_kiub_mula: Vector2 = husk3.global_position
	for i in 150:
		await get_tree().physics_frame
		if not bool(husk3.get("melekat_dinding")):
			lekat_sudut = false
		max_jauh_kiub = maxf(max_jauh_kiub, _jarak_ke_segi(husk3.global_position, pusat_kiub, saiz_kiub))
	var gerak_kiub: float = pos_kiub_mula.distance_to(husk3.global_position)
	_semak(lekat_sudut and max_jauh_kiub <= 15.5 and gerak_kiub <= 0.5,
		"Husk kekal melekat dan pegun pada kiub (jarak maks %.2f px, gerak %.2f px)"
		% [max_jauh_kiub, gerak_kiub])
	_semak(not bool(husk3.call("_dalam_dinding")),
		"Husk tidak tersangkut dalam kiub semasa pegun")
	husk3.queue_free()
	kiub.queue_free()
	await get_tree().physics_frame

	# --- 4) Cermin MP: tiada AI/rayapan tempatan; posisi hanya dari server ---
	var cermin: CharacterBody2D = HUSK.instantiate()
	cermin.set_meta("dari_server", true)
	akar.add_child(cermin)
	cermin.global_position = Vector2(400.0, 200.0)
	await get_tree().physics_frame
	for i in 20:
		await get_tree().physics_frame
	_semak(not cermin.is_physics_processing() and cermin.global_position.is_equal_approx(Vector2(400.0, 200.0)),
		"Cermin MP Husk tidak bergerak sendiri; posisi ikut snapshot server")
	cermin.queue_free()
	await get_tree().physics_frame

	print("SELESAI: ", "SEMUA LULUS" if lulus else "ADA GAGAL")
	get_tree().quit(0 if lulus else 1)
