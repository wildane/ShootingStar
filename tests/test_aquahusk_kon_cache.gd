extends Node2D

## Ujian prestasi kon Flashlight TheAquaHusk:
## - BILANGAN_RAY = 11 dan poligon kon ada 12 titik (asal + 11 hujung).
## - Kon tidak dikira semula setiap panggilan; guna semula poligon dan jarak
##   dalam selang 2 frame fizik bila pemain tidak bergerak/berpusing.
## - Pemain bergerak/berpusing melebihi ambang kecil mencetuskan kiraan baru.
## - _cache_kon tidak dikosongkan setiap _kemas_kini; ikut frame fizik dan kunci.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const GunAutoRef := preload("res://scene/astro/GunAutoFire.gd")

const ID_FLASHLIGHT := "item_0047"
const POS_AREA := Vector2(-312.0, -992.0)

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
	pemain.name = "PemainKonCache"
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


func _jalan() -> void:
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)

	var pemain := _buat_pemain(POS_AREA + Vector2(100.0, 100.0))
	EquipRef.set_slot(pemain, "right_hand", ID_FLASHLIGHT, EquipRef.data_lalai(ID_FLASHLIGHT))
	await get_tree().physics_frame
	await get_tree().physics_frame

	luas.call("_kemas_kini", 0.016)
	var bil_awal: int = int(luas.get("bilangan_kira_kon"))
	var poly_awal: PackedVector2Array = luas.get("poly_kon")
	var jarak_awal: float = float(luas.get("jarak_kon"))
	_semak(bool(luas.get("lampu_menyala")) and bil_awal >= 1 \
			and KAWASAN_SCRIPT.BILANGAN_RAY == 11 \
			and SuluhanRef.BILANGAN_RAY == 11 \
			and poly_awal.size() == SuluhanRef.BILANGAN_RAY + 1,
		"KC1: Kon guna 11 ray dan poligon ada 12 titik (asal + 11 hujung)")

	# Panggilan berulang dalam frame fizik sama, pemain diam -> guna semula.
	for i in 3:
		luas.call("_kemas_kini", 0.016)
	var bil_sama: int = int(luas.get("bilangan_kira_kon"))
	var poly_sama: PackedVector2Array = luas.get("poly_kon")
	_semak(bil_sama == bil_awal and poly_sama == poly_awal \
			and absf(float(luas.get("jarak_kon")) - jarak_awal) <= 0.001,
		"KC2: Pemain diam -> poligon dan jarak kon diguna semula (tiada kiraan baru)")

	# Selepas 2 frame fizik, kon dikira semula walaupun pemain diam.
	await get_tree().physics_frame
	await get_tree().physics_frame
	luas.call("_kemas_kini", 0.016)
	var bil_selang: int = int(luas.get("bilangan_kira_kon"))
	_semak(bil_selang > bil_sama,
		"KC3: Selepas 2 frame fizik kon dikira semula walaupun pemain diam")

	# Gerak melebihi ambang kecil -> kira semula serta-merta.
	pemain.global_position += Vector2(10.0, 0.0)
	luas.call("_kemas_kini", 0.016)
	var bil_gerak: int = int(luas.get("bilangan_kira_kon"))
	_semak(bil_gerak == bil_selang + 1,
		"KC4: Pemain bergerak melebihi ambang -> kon dikira semula")

	# Pusing melebihi ambang kecil -> kira semula serta-merta.
	var sprite := pemain.get_node("SpriteBase") as Node2D
	sprite.rotation += 0.2
	luas.call("_kemas_kini", 0.016)
	var bil_pusing: int = int(luas.get("bilangan_kira_kon"))
	_semak(bil_pusing == bil_gerak + 1,
		"KC5: Pemain berpusing melebihi ambang -> kon dikira semula")

	# Visual dan semakan guna poligon yang sama.
	var arah: Vector2 = GunAutoRef.arah_hadap(pemain)
	var dalam: Vector2 = pemain.global_position + arah * 100.0
	var luar: Vector2 = pemain.global_position + arah * 400.0
	var poly_visual: PackedVector2Array = luas.get("poly_kon")
	_semak(bool(luas.call("disuluh_flashlight", dalam)) \
			and not bool(luas.call("disuluh_flashlight", luar)) \
			and Geometry2D.is_point_in_polygon(luas.to_local(dalam), poly_visual) \
			and not Geometry2D.is_point_in_polygon(luas.to_local(luar), poly_visual),
		"KC6: Semakan suluhan guna poligon kon visual yang sama (jarak 300 px kekal)")

	# _cache_kon tidak dikosongkan setiap _kemas_kini.
	var sasaran := Node2D.new()
	add_child(sasaran)
	var tangan: String = str(luas.get("tangan_flashlight"))
	luas.call("_poly_untuk_sumber", pemain, "flashlight", tangan, arah, sasaran)
	var cache_saiz: int = (luas.get("_cache_kon") as Dictionary).size()
	luas.call("_kemas_kini", 0.016)
	_semak(cache_saiz == 1 and (luas.get("_cache_kon") as Dictionary).size() == 1,
		"KC7: _cache_kon dikekalkan oleh _kemas_kini dalam frame fizik sama")
	await get_tree().physics_frame
	luas.call("_poly_untuk_sumber", pemain, "flashlight", tangan, arah, sasaran)
	_semak(int(luas.get("_cache_bingkai")) == Engine.get_physics_frames() \
			and (luas.get("_cache_kon") as Dictionary).size() == 1,
		"KC8: Cache kon ikut bingkai fizik dan kunci sedia ada")

	pemain.queue_free()
	sasaran.queue_free()
	luas.queue_free()
	await get_tree().process_frame
	print("HASIL_KON_CACHE=%s" % ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
