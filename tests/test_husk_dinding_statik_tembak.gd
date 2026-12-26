extends Node2D

## Ujian regresi husk kekal di dinding dan menembak:
## - Husk yang sampai ke dinding kekal pegun (dalam jarak kecil) selama 1 saat.
## - Husk tetap melekat dan tidak tembus/tersangkut dalam dinding.
## - Husk menembak lendir bila pemain dalam jarak dan garis penglihatan.
## - Husk tetap di dinding dan balas tembak selepas pemain serang husk.
## - Husk berhenti menembak bila pemain jauh atau terlindung dinding.
## - SP dan MP (-- --mod=mp): MP guna logik husk server yang sama; cermin klien
##   tidak menjalankan AI/tembakan tempatan.

const HUSK := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")

class PemainUji extends CharacterBody2D:
	var hp: int = 10
	var kena: int = 0

	func _ready() -> void:
		add_to_group("Player")
		collision_layer = 1
		collision_mask = 0
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		var bentuk := CollisionShape2D.new()
		var kapsul := CapsuleShape2D.new()
		kapsul.radius = 6.0
		kapsul.height = 18.0
		bentuk.shape = kapsul
		add_child(bentuk)
		set_physics_process(false)

	func take_damage(jumlah: float) -> void:
		hp -= int(jumlah)
		kena += 1

var lulus: bool = true
var mp_mode: bool = false
var _bil_lendir: int = 0
var _lendir_terakhir: Node = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	if not child_entered_tree.is_connected(_on_anak_masuk):
		child_entered_tree.connect(_on_anak_masuk)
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
		_lendir_terakhir = nod


func _buat_dinding(pos: Vector2, saiz: Vector2, lapisan: int = 2) -> StaticBody2D:
	var badan := StaticBody2D.new()
	badan.name = "DindingUji"
	badan.collision_layer = lapisan
	badan.collision_mask = 0
	var bentuk := CollisionShape2D.new()
	var segi := RectangleShape2D.new()
	segi.size = saiz
	bentuk.shape = segi
	badan.add_child(bentuk)
	add_child(badan)
	badan.global_position = pos
	return badan


func _buat_pemain(pos: Vector2) -> PemainUji:
	var pemain := PemainUji.new()
	pemain.name = "PemainUji"
	add_child(pemain)
	pemain.global_position = pos
	return pemain


func _buat_husk(pos: Vector2) -> CharacterBody2D:
	var husk: CharacterBody2D = HUSK.instantiate()
	add_child(husk)
	husk.global_position = pos
	husk.zona_batas = Rect2(-9000.0, -9000.0, 18000.0, 18000.0)
	husk.pintu_masuk = Vector2(0.0, 99999.0)
	husk.jarak_pintu = 1.0
	husk.max_radius = 99999.0
	husk.detection_radius = 220.0
	husk.jarak_tembak = 150.0
	husk.cooldown_tembak = 0.15
	husk.max_hp = 10
	return husk


func _jarak_ke_segi(titik: Vector2, pusat: Vector2, saiz: Vector2) -> float:
	var setengah: Vector2 = saiz * 0.5
	var dx: float = maxf(absf(titik.x - pusat.x) - setengah.x, 0.0)
	var dy: float = maxf(absf(titik.y - pusat.y) - setengah.y, 0.0)
	if dx > 0.0 or dy > 0.0:
		return sqrt(dx * dx + dy * dy)
	return absf(minf(setengah.x - absf(titik.x - pusat.x), setengah.y - absf(titik.y - pusat.y)))


func _tunggu_frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _uji_satu_kes(label: String, x_asas: float) -> void:
	var pusat_dinding := Vector2(x_asas + 200.0, 0.0)
	var saiz_dinding := Vector2(40.0, 100.0)
	var dinding: StaticBody2D = _buat_dinding(pusat_dinding, saiz_dinding, 2)
	var muka_kiri: float = pusat_dinding.x - saiz_dinding.x * 0.5
	var pemain: PemainUji = _buat_pemain(Vector2(x_asas - 900.0, 0.0))
	var husk: CharacterBody2D = _buat_husk(Vector2(x_asas + 160.0, 0.0))

	var melekat: bool = false
	for _i in 300:
		await get_tree().physics_frame
		if bool(husk.get("melekat_dinding")):
			melekat = true
			break
	_semak(melekat, "%s: husk melekat pada dinding segi empat selepas merapati" % label)
	await _tunggu_frames(20)

	var titik_dinding: Vector2 = husk.global_position
	var jarak_muka: float = absf(husk.global_position.x - muka_kiri)
	_semak(jarak_muka >= 7.0 and jarak_muka <= 14.5,
		"%s: husk pada permukaan, tidak terapung atau tertanam (%.2f px)" % [label, jarak_muka])
	_semak(not bool(husk.call("_dalam_dinding")),
		"%s: husk tidak tersangkut dalam dinding" % label)

	# 1 saat: husk mesti kekal dalam jarak kecil dari titik dinding (tak merayap).
	var drift_maks: float = 0.0
	var kekal_lekat: bool = true
	var jarak_maks_dinding: float = 0.0
	for _i in 60:
		await get_tree().physics_frame
		drift_maks = maxf(drift_maks, husk.global_position.distance_to(titik_dinding))
		jarak_maks_dinding = maxf(jarak_maks_dinding,
			_jarak_ke_segi(husk.global_position, pusat_dinding, saiz_dinding))
		if not bool(husk.get("melekat_dinding")):
			kekal_lekat = false
	_semak(kekal_lekat and drift_maks <= 0.5,
		"%s: husk kekal diam di dinding dalam 1 saat (drift maks %.3f px)" % [label, drift_maks])
	_semak(jarak_maks_dinding <= 15.5,
		"%s: husk kekal dekat permukaan dinding (jarak maks %.2f px)" % [label, jarak_maks_dinding])

	# Pemain dalam jarak dan nampak: husk mesti tembak lendir tanpa bergerak.
	pemain.global_position = husk.global_position + Vector2(-70.0, 0.0)
	husk.set("cooldown_lendir", 0.0)
	_bil_lendir = 0
	_lendir_terakhir = null
	for _i in 30:
		await get_tree().physics_frame
		drift_maks = maxf(drift_maks, husk.global_position.distance_to(titik_dinding))
	var arah_lendir_ok: bool = _lendir_terakhir is Node2D \
		and (_lendir_terakhir as Node2D).global_position.x < husk.global_position.x
	_semak(_bil_lendir >= 1, "%s: husk menembak lendir bila pemain dalam jarak dan nampak (%d)" % [label, _bil_lendir])
	_semak(arah_lendir_ok, "%s: lendir ditembak ke arah pemain" % label)
	_semak(drift_maks <= 0.5 and bool(husk.get("melekat_dinding")),
		"%s: husk kekal diam di dinding semasa menembak (drift %.3f px)" % [label, drift_maks])

	# Pemain serang husk: husk kekal di dinding dan balas tembak.
	var bil_sebelum: int = _bil_lendir
	husk.set("hp", 10)
	husk.set("cooldown_lendir", 0.0)
	husk.call("take_damage", 1.0)
	for _i in 20:
		await get_tree().physics_frame
		drift_maks = maxf(drift_maks, husk.global_position.distance_to(titik_dinding))
	_semak(_bil_lendir > bil_sebelum and int(husk.get("hp")) == 9,
		"%s: husk serang balas dengan lendir selepas diserang (%d -> %d)" % [label, bil_sebelum, _bil_lendir])
	_semak(drift_maks <= 0.5 and bool(husk.get("melekat_dinding")),
		"%s: husk tidak keluar dari dinding selepas diserang (drift %.3f px)" % [label, drift_maks])

	# Pemain jauh: husk mesti berhenti menembak dan tetap diam.
	pemain.global_position = husk.global_position + Vector2(-500.0, 0.0)
	husk.set("cooldown_lendir", 0.0)
	await _tunggu_frames(5)
	var bil_jauh: int = _bil_lendir
	for _i in 60:
		await get_tree().physics_frame
		drift_maks = maxf(drift_maks, husk.global_position.distance_to(titik_dinding))
	_semak(_bil_lendir == bil_jauh,
		"%s: husk berhenti menembak bila pemain jauh (%d -> %d)" % [label, bil_jauh, _bil_lendir])

	# Pemain di sebalik dinding: garis penglihatan terlindung, tiada tembakan.
	pemain.global_position = Vector2(pusat_dinding.x + saiz_dinding.x * 0.5 + 22.0, 0.0)
	husk.set("cooldown_lendir", 0.0)
	await _tunggu_frames(5)
	var bil_terlindung: int = _bil_lendir
	for _i in 60:
		await get_tree().physics_frame
		drift_maks = maxf(drift_maks, husk.global_position.distance_to(titik_dinding))
	_semak(_bil_lendir == bil_terlindung,
		"%s: husk berhenti menembak bila pemain terlindung dinding (%d -> %d)"
		% [label, bil_terlindung, _bil_lendir])
	_semak(drift_maks <= 0.5 and bool(husk.get("melekat_dinding")),
		"%s: husk kekal diam di dinding sepanjang ujian (drift %.3f px)" % [label, drift_maks])

	husk.queue_free()
	await _tunggu_frames(3)

	# Tepi/sudut dinding segi empat: husk tetap melekat dan diam.
	pemain.global_position = Vector2(x_asas - 900.0, 0.0)
	var husk_tepi: CharacterBody2D = _buat_husk(
		Vector2(pusat_dinding.x - saiz_dinding.x * 0.5 - 35.0,
			pusat_dinding.y + saiz_dinding.y * 0.5 + 5.0))
	var lekat_tepi: bool = false
	for _i in 300:
		await get_tree().physics_frame
		if bool(husk_tepi.get("melekat_dinding")):
			lekat_tepi = true
			break
	await _tunggu_frames(20)
	var pos_tepi: Vector2 = husk_tepi.global_position
	var drift_tepi: float = 0.0
	for _i in 60:
		await get_tree().physics_frame
		drift_tepi = maxf(drift_tepi, husk_tepi.global_position.distance_to(pos_tepi))
	_semak(lekat_tepi and drift_tepi <= 0.5 and bool(husk_tepi.get("melekat_dinding"))
			and not bool(husk_tepi.call("_dalam_dinding")),
		"%s: husk di tepi/sudut dinding kekal pegun dan tidak tersangkut (drift %.3f px)"
		% [label, drift_tepi])
	husk_tepi.queue_free()
	pemain.queue_free()
	dinding.queue_free()
	await _tunggu_frames(3)


func _uji_mirror_mp() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	var akar := Node2D.new()
	akar.name = "IbuCerminMP"
	add_child(akar)
	var pemain: PemainUji = PemainUji.new()
	pemain.name = "PemainCerminMP"
	akar.add_child(pemain)
	pemain.global_position = Vector2(0.0, 0.0)
	var cermin: CharacterBody2D = HUSK.instantiate()
	cermin.set_meta("dari_server", true)
	akar.add_child(cermin)
	cermin.global_position = Vector2(70.0, 0.0)
	_bil_lendir = 0
	await _tunggu_frames(20)
	_semak(not cermin.is_physics_processing()
			and cermin.global_position.distance_to(Vector2(70.0, 0.0)) <= 0.01,
		"MP: cermin husk klien tidak bergerak sendiri")
	_semak(_bil_lendir == 0,
		"MP: cermin husk klien tidak menembak sendiri (server pemilik AI)")
	akar.queue_free()
	await _tunggu_frames(3)


func _jalan() -> void:
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.mod_server = true
		await _uji_satu_kes("MP server", 4000.0)
		await _uji_mirror_mp()
		NetworkManager.aktif = false
		NetworkManager.mod_server = false
	else:
		await _uji_satu_kes("SP", 0.0)
	_semak(lulus, "semua ujian husk kekal dinding dan tembak lulus")
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
