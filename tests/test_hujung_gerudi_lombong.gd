extends Node2D

# Ujian syarat ketukan gerudi Mining Ship. Lombong hanya berlaku bila HUJUNG
# gerudi menyentuh permukaan objek lombong, bukan bila pusat kapal dalam
# jarak 64 px.
#   (a) Hujung gerudi jauh dari batu: tiada ketukan, HP kekal, tiada hasil.
#   (b) Hujung gerudi bersentuh: ketukan berlaku setiap 0.5 saat.
#   (c) Objek hanyut jauh: ketukan berhenti serta-merta.
#   (d) Kapal di dalam objek: ditolak ke had tembus 8 px, kemudian berundur
#       dan ketukan berhenti.
#   (e) Dinding layer 2 kekal pejal walaupun tembus lombong hidup.
#   (f) Kapal kecil tidak berubah: berhenti pada sempadan meteorit.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")
const BentukLombongRef := preload("res://scene/meteorite/bentuk_lombong.gd")

const JEJARI_METEORIT: float = 25.5

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


## Meteorit pegun untuk ujian: tiada hanyut, tiada putaran, tiada lompat tepi.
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


## Kapal ujian: proses enjin dimatikan supaya bingkai fizik hanya dijalankan
## bila ujian memanggilnya, jadi kiraan ketukan tepat.
func _sedia_kapal(ibu: Node2D, adegan: PackedScene, pos: Vector2) -> Node2D:
	var kapal: Node2D = adegan.instantiate()
	ibu.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = pos
	kapal.set("_dipandu", true)
	return kapal


## Jalankan logik lombong selama `saat` detik pada 60 bingkai sesaat.
func _lombong(kapal: Node2D, saat: float) -> void:
	var bingkai: int = int(round(saat * 60.0))
	for _i in bingkai:
		kapal.call("_kemas_kini_senjata", 1.0 / 60.0)


func _bingkai_fizik(kapal: Node2D, banyak: int) -> void:
	for _i in banyak:
		kapal.call("_physics_process", 1.0 / 60.0)


func _hujung(kapal: Node2D) -> Vector2:
	return kapal.call("_hujung_gerudi")


func _jalan() -> void:
	var akar := Node2D.new()
	akar.name = "LevelUjian"
	add_child(akar)
	await get_tree().process_frame

	var kapal: Node2D = _sedia_kapal(akar, KAPAL_LOMBONG, Vector2.ZERO)
	await get_tree().process_frame
	_semak(int(kapal.get("collision_mask")) == 154, "kapal lombong mula dengan mask 154")

	# Hujung gerudi ialah 15 px di hadapan pusat kapal.
	_semak(absf(_hujung(kapal).distance_to(kapal.global_position + Vector2(0.0, -15.0))) < 0.01,
		"hujung gerudi 15 px di hadapan pusat kapal")

	var meteor: Node2D = _buat_meteorit(akar, Vector2(0.0, -60.0))
	await get_tree().process_frame

	# --- (a) Hujung gerudi jauh dari batu (pusat kapal hanya 60 px) ---
	kapal.set("_alat_aktif", true)
	_lombong(kapal, 2.0)
	_semak(int(meteor.get("hp")) == 10, "a: hujung gerudi jauh dari batu, HP meteorit kekal 10")
	_semak(kapal.get("_sasaran_lombong") == null, "a: tiada sasaran lombong bila hujung tidak bersentuh")
	_semak(kapal.get("_gerudi").menyentuh == false, "a: gerudi tidak menujah bila hujung tidak bersentuh")
	_semak((kapal.get("simpanan") as Array).is_empty(), "a: tiada hasil lombong (tiada popup +1)")
	_semak(int(meteor.get("jumlah_dilombong")) == 0, "a: tiada ketukan direkod pada meteorit")
	_semak(int(kapal.get("collision_mask")) == 146, "a: mask tembus 146 kerana alat hidup")

	# --- (b) Hujung gerudi bersentuh permukaan (5 px masuk ke dalam batu) ---
	_pindah_meteorit(meteor, Vector2(0.0, -(JEJARI_METEORIT + 15.0 - 5.0)))
	_lombong(kapal, 1.1)
	_semak(kapal.get("_sasaran_lombong") == meteor, "b: meteorit jadi sasaran bila hujung bersentuh")
	_semak(kapal.get("_gerudi").menyentuh == true, "b: gerudi menujah bila hujung bersentuh")
	_semak(int(meteor.get("hp")) == 8, "b: 2 ketukan dalam 1.1 saat (0.5 saat setiap ketukan)")
	_semak(int(meteor.get("jumlah_dilombong")) == 0, "b: kaunter lombong pemain tidak berubah (lombong guna HP sahaja)")

	# --- (c) Objek hanyut jauh: ketukan berhenti serta-merta ---
	_pindah_meteorit(meteor, Vector2(0.0, -60.0))
	_lombong(kapal, 1.0)
	_semak(int(meteor.get("hp")) == 8, "c: objek hanyut jauh, HP tidak berkurang lagi")
	_semak(kapal.get("_sasaran_lombong") == null, "c: sasaran dilepas bila hujung tidak bersentuh")
	_semak(kapal.get("_sasaran_gegar") == null, "c: sentakan meteorit dihentikan")

	# --- (d) Kapal di dalam objek: had tembus 8 px, kemudian berundur ---
	_pindah_meteorit(meteor, Vector2(0.0, -20.0))
	_lombong(kapal, 0.05)
	_bingkai_fizik(kapal, 1)
	var jarak: float = kapal.global_position.distance_to(meteor.global_position)
	var jidar: float = BentukLombongRef.jarak_bertanda(meteor, kapal.global_position)
	_semak(jidar >= 8.0 - 0.5, "d: kapal di dalam poligon ditolak ke had tembus (8 px, jidar %.2f)" % jidar)
	_lombong(kapal, 0.05)
	_semak(kapal.get("_sasaran_lombong") == meteor, "d: hujung gerudi masih bersentuh pada had tembus")
	# Kapal berundur jauh: ketukan mesti berhenti.
	kapal.global_position = Vector2(0.0, 40.0)
	_bingkai_fizik(kapal, 1)
	_lombong(kapal, 1.0)
	_semak(int(meteor.get("hp")) == 8, "d: kapal berundur, HP tidak berkurang")
	_semak(kapal.get("_sasaran_lombong") == null, "d: kapal berundur, tiada sasaran")

	# --- (e) Dinding layer 2 kekal pejal walaupun tembus lombong hidup ---
	_pindah_meteorit(meteor, Vector2(500.0, 500.0))
	var dinding := StaticBody2D.new()
	dinding.name = "DindingUjian"
	dinding.collision_layer = 2
	dinding.collision_mask = 0
	var bentuk_dinding := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = Vector2(200.0, 10.0)
	bentuk_dinding.shape = segi
	dinding.add_child(bentuk_dinding)
	dinding.global_position = Vector2(0.0, -40.0)
	akar.add_child(dinding)
	kapal.global_position = Vector2.ZERO
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	await get_tree().process_frame
	await get_tree().physics_frame
	for _i in 25:
		kapal.call("_gerak_kapal", Vector2(0.0, -8.0))
	_semak(int(kapal.get("collision_mask")) == 146, "e: tembus lombong hidup semasa ujian dinding")
	_semak(kapal.global_position.y >= -20.0, "e: dinding layer 2 tetap menyekat kapal lombong")
	dinding.queue_free()

	# --- (f) Kapal kecil tidak berubah: berhenti pada sempadan meteorit ---
	var kecil: Node2D = _sedia_kapal(akar, KAPAL_KECIL, Vector2(0.0, 300.0))
	var meteor2: Node2D = _buat_meteorit(akar, Vector2(0.0, 240.0))
	await get_tree().process_frame
	await get_tree().physics_frame
	_semak(int(kecil.get("collision_mask")) == 154, "f: kapal kecil kekal mask 154")
	for _i in 25:
		kecil.call("_gerak_kapal", Vector2(0.0, -8.0))
	var jarak_kecil: float = kecil.global_position.distance_to(meteor2.global_position)
	var jidar_kecil: float = BentukLombongRef.jarak_bertanda(meteor2, kecil.global_position)
	_semak(jidar_kecil >= 16.0 - 0.5 and kecil.global_position.y > meteor2.global_position.y,
		"f: kapal kecil berhenti pada sempadan poligon meteorit (jidar %.2f px)" % jidar_kecil)
	_semak(int(kecil.get("collision_mask")) == 154, "f: kapal kecil tidak membuka layer lombong")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
