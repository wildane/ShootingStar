extends Node2D

## Biome lebah: dibina sepenuhnya dalam kod supaya mudah dialih dan dilaras.
## Terdiri daripada nebula latar, satu sarang besar, bunga nektar, kristal
## madu hiasan, koloni lebah pekerja + pengawal, dan debu madu yang hanyut.
##
## Biome juga menguruskan respawn koloni (bilangan lebah adalah tetap):
## - pekerja (lebah kecil) kembali selepas `masa_respawn_kecil` (1 minit),
## - pengawal dan ratu (lebah besar) selepas `masa_respawn_besar` (2 minit),
## - bila SEMUA lebah mati, sarang sunyi selama `masa_respawn_semua` (5 minit)
##   supaya pemain boleh menghampiri sarang, kemudian seluruh koloni lahir
##   semula seperti asal.

const BUNGA_TEX: Texture2D = preload("res://scene/biome_lebah/bunga_nektar.png")
const KRISTAL_TEX: Texture2D = preload("res://scene/biome_lebah/kristal_madu.png")
const NEBULA_TEX: Texture2D = preload("res://scene/biome_lebah/nebula_lebah.png")
const SARANG: PackedScene = preload("res://scene/biome_lebah/SarangLebah.tscn")
const NEBULA_SHADER: Shader = preload("res://scene/biome_lebah/nebula_lebah.gdshader")
const PEKERJA: PackedScene = preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const PENGAWAL: PackedScene = preload("res://scene/Mob/Lebah/LebahPengawal.tscn")
const RATU: PackedScene = preload("res://scene/Mob/Lebah/LebahRatu.tscn")

@export_group("Saiz Biome")
@export var jejari_biome: float = 430.0
@export var jarak_bunga_min: float = 140.0
@export var jarak_bunga_maks: float = 300.0

@export_group("Isi Biome")
@export var jumlah_bunga: int = 8
@export var jumlah_kristal: int = 12
@export var jumlah_pekerja: int = 6
@export var jumlah_pengawal: int = 2
@export var jumlah_debu: int = 44

@export_group("Respawn")
## Lebah kecil (pekerja) kembali selepas masa ini.
@export var masa_respawn_kecil: float = 60.0
## Lebah besar (pengawal, ratu) kembali selepas masa ini.
@export var masa_respawn_besar: float = 120.0
## Bila semua lebah mati, sarang sunyi selama ini sebelum koloni lahir semula.
@export var masa_respawn_semua: float = 300.0

@export_group("Benih")
@export var benih: int = 20261208

var rng := RandomNumberGenerator.new()
var sarang: Node2D = null

# Setiap lebah ada satu slot: scene, sama ada lebah besar, posisi lahir, dan
# baki masa sebelum ia lahir semula (0 = sedang hidup).
var _slot: Array[Dictionary] = []
var _kosong: bool = false
var _masa_semua: float = 0.0
var _pemain_mati: bool = false


func _ready() -> void:
	add_to_group("BiomeLebah")
	rng.seed = benih
	_bina_nebula()
	_bina_sarang()
	_bina_bunga()
	_bina_kristal()
	_bina_lebah(PEKERJA, jumlah_pekerja, false)
	_bina_lebah(PENGAWAL, jumlah_pengawal, true)
	_bina_debu()
	print("[BiomeLebah] siap: ", jumlah_bunga, " bunga, ", jumlah_pekerja, " pekerja, ",
			jumlah_pengawal, " pengawal")


func _process(delta: float) -> void:
	_semak_pemain_mati()

	# Bantuan ratu bukan ahli slot, jadi kematiannya tidak memanggil
	# _on_lebah_mati; semak di sini supaya timer 5 minit tetap bermula.
	if not _kosong and _semua_mati():
		_mula_kosong()
		return

	# Koloni musnah: kira detik sampai semua lebah lahir semula.
	if _kosong:
		_masa_semua = maxf(_masa_semua - delta, 0.0)
		if _sah_sarang() and sarang.has_method("paparkan_pemasa"):
			sarang.paparkan_pemasa(_masa_semua)
		if _masa_semua <= 0.0:
			_lahir_semula_koloni()
		return

	for i in _slot.size():
		var data: Dictionary = _slot[i]
		if data["hidup"]:
			continue
		data["baki"] -= delta
		if data["baki"] <= 0.0:
			_lahir(i)


func _bina_nebula() -> void:
	var latar := Sprite2D.new()
	latar.name = "NebulaLebah"
	latar.texture = NEBULA_TEX
	latar.z_index = -20
	latar.modulate = Color(1.0, 0.95, 0.88, 0.72)
	latar.scale = Vector2(1.7, 1.7)
	# Topeng awan: tepi imej segi empat dipotong bergumpal supaya sempadan
	# biome tidak nampak lurus macam petak.
	var bahan := ShaderMaterial.new()
	bahan.shader = NEBULA_SHADER
	latar.material = bahan
	add_child(latar)


func _bina_sarang() -> void:
	sarang = SARANG.instantiate()
	add_child(sarang)
	sarang.global_position = global_position + Vector2(0.0, -20.0)


func _bina_bunga() -> void:
	for i in jumlah_bunga:
		var bunga := Sprite2D.new()
		bunga.name = "BungaNektar%d" % (i + 1)
		bunga.texture = BUNGA_TEX
		bunga.scale = Vector2.ONE * rng.randf_range(0.18, 0.28)
		bunga.z_index = -2
		bunga.rotation = rng.randf() * TAU
		add_child(bunga)
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(jarak_bunga_min, jarak_bunga_maks)
		bunga.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		bunga.add_to_group("BungaNektar")

		# Bunga bergoyang perlahan dan berdenyut cahaya.
		var asas: float = bunga.rotation
		var goyang := create_tween().set_loops()
		goyang.tween_property(bunga, "rotation", asas + 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas - 0.08, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		goyang.tween_property(bunga, "rotation", asas, rng.randf_range(1.6, 2.6)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		var cahaya := create_tween().set_loops()
		cahaya.tween_property(bunga, "modulate", Color(1.14, 1.1, 1.0, 1.0), rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)
		cahaya.tween_property(bunga, "modulate", Color.WHITE, rng.randf_range(1.0, 1.7)) \
			.set_trans(Tween.TRANS_SINE)


func _bina_kristal() -> void:
	for i in jumlah_kristal:
		var kristal := Sprite2D.new()
		kristal.name = "KristalMadu%d" % (i + 1)
		kristal.texture = KRISTAL_TEX
		kristal.scale = Vector2.ONE * rng.randf_range(0.14, 0.26)
		kristal.z_index = -3
		kristal.rotation = rng.randf() * TAU
		kristal.modulate = Color(1.0, 0.95, 0.82, 0.95)
		add_child(kristal)
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(90.0, jejari_biome * 0.95)
		kristal.global_position = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		kristal.add_to_group("KristalMadu")


func _bina_lebah(scene: PackedScene, bilangan: int, besar: bool) -> void:
	for i in bilangan:
		var sudut := rng.randf() * TAU
		var jarak := rng.randf_range(40.0, 150.0)
		var posisi: Vector2 = global_position + Vector2(cos(sudut), sin(sudut)) * jarak
		_slot.append({
			"scene": scene,
			"besar": besar,
			"hidup": true,
			"baki": 0.0,
			"posisi": posisi,
		})
		_lahir(_slot.size() - 1)


func _bina_debu() -> void:
	var debu := CPUParticles2D.new()
	debu.name = "DebuMadu"
	debu.z_index = -4
	debu.amount = jumlah_debu
	debu.lifetime = 7.0
	debu.preprocess = 3.0
	debu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	debu.emission_sphere_radius = jejari_biome * 0.85
	debu.direction = Vector2(0, -1)
	debu.spread = 180.0
	debu.gravity = Vector2.ZERO
	debu.initial_velocity_min = 2.0
	debu.initial_velocity_max = 10.0
	debu.scale_amount_min = 0.5
	debu.scale_amount_max = 1.6
	debu.color = Color(1.0, 0.82, 0.42, 0.55)
	add_child(debu)
	debu.emitting = true


# ---- respawn koloni --------------------------------------------------

## Lahirkan lebah bagi satu slot.
func _lahir(indeks: int) -> void:
	if indeks < 0 or indeks >= _slot.size():
		return
	var data: Dictionary = _slot[indeks]
	var adegan: PackedScene = data["scene"]
	var lebah = adegan.instantiate()
	add_child(lebah)
	lebah.global_position = data["posisi"]
	data["hidup"] = true
	data["baki"] = 0.0
	if lebah.has_signal("mati"):
		lebah.mati.connect(_on_lebah_mati.bind(indeks))


## Ratu yang keluar dari sarang juga dikira ahli koloni supaya kematiannya
## ada respawn sendiri dan diambil kira dalam kiraan "semua mati".
func daftar_ratu(ratu: Node2D) -> void:
	if ratu == null:
		return
	var indeks: int = _slot.size()
	_slot.append({
		"scene": RATU,
		"besar": true,
		"hidup": true,
		"baki": 0.0,
		"posisi": ratu.global_position,
	})
	if ratu.has_signal("mati"):
		ratu.mati.connect(_on_lebah_mati.bind(indeks))


func _on_lebah_mati(indeks: int) -> void:
	if indeks < 0 or indeks >= _slot.size():
		return
	var data: Dictionary = _slot[indeks]
	if not data["hidup"]:
		return
	data["hidup"] = false
	data["baki"] = masa_respawn_besar if data["besar"] else masa_respawn_kecil
	if _semua_mati():
		_mula_kosong()


func _semua_mati() -> bool:
	for data in _slot:
		if data["hidup"]:
			return false
	# Bantuan ratu bukan ahli slot; selagi ada lebah hidup, koloni belum musnah.
	for l in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(l) and not l.is_dying:
			return false
	return _slot.size() > 0


func _mula_kosong() -> void:
	if _kosong:
		return
	_kosong = true
	_masa_semua = masa_respawn_semua
	# Tiada siapa tinggal untuk menyerang; sarang pasif supaya pemain boleh
	# menghampiri dan menunggu detik respawn.
	if _sah_sarang() and sarang.has_method("set_pasif"):
		sarang.set_pasif(true)
	Sfx.mainkan_di("lebah_amaran", global_position, -14.0, 0.7)
	print("[BiomeLebah] seluruh koloni mati; sarang sunyi ", masa_respawn_semua, "s")


func _lahir_semula_koloni() -> void:
	_kosong = false
	_masa_semua = 0.0
	for i in _slot.size():
		if not _slot[i]["hidup"]:
			_lahir(i)
	# Kitaran baru: sarang melahirkan ratu dengan HP penuh di sarangnya.
	if not _ada_slot_ratu():
		var posisi: Vector2 = sarang.global_position if _sah_sarang() else global_position
		_slot.append({
			"scene": RATU,
			"besar": true,
			"hidup": false,
			"baki": 0.0,
			"posisi": posisi,
		})
		_lahir(_slot.size() - 1)
	if _sah_sarang() and "ratu_keluar" in sarang:
		sarang.ratu_keluar = true
	if _sah_sarang():
		if sarang.has_method("set_pasif"):
			sarang.set_pasif(false)
		if sarang.has_method("tenang"):
			sarang.tenang()
	print("[BiomeLebah] koloni lahir semula: ", bilangan_hidup(), " lebah")


func _ada_slot_ratu() -> bool:
	for data in _slot:
		if data["scene"] == RATU:
			return true
	return false


## Pemain mati: semua lebah berhenti menyerang dan pulang ke sarang, kemarahan
## dibuang, dan kitaran respawn ratu bermula semula supaya sarang membina
## koloni baru selepas timernya habis.
func _semak_pemain_mati() -> void:
	var pemain := get_tree().get_first_node_in_group("Player")
	var mati: bool = false
	if is_instance_valid(pemain):
		var hc: Node = pemain.get_node_or_null("HealthComponent")
		if hc != null and ("is_dead" in hc):
			mati = bool(hc.is_dead)
	if mati and not _pemain_mati:
		_pemain_mati = true
		_pulangkan_koloni()
	elif not mati and _pemain_mati:
		_pemain_mati = false


func _pulangkan_koloni() -> void:
	for l in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(l) and not l.is_dying and l.has_method("_patah_balik"):
			l._patah_balik()
	for data in _slot:
		if data["hidup"]:
			continue
		if data["scene"] == RATU:
			data["baki"] = masa_respawn_besar
	print("[BiomeLebah] pemain mati: koloni pulang, kitaran sarang bermula semula")


func bilangan_hidup() -> int:
	var bil: int = 0
	for data in _slot:
		if data["hidup"]:
			bil += 1
	return bil


func _sah_sarang() -> bool:
	return sarang != null and is_instance_valid(sarang)
