class_name SarangLebah
extends Area2D

const AnimasiMasukRef := preload("res://scene/kesan/AnimasiMasuk.gd")

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")

## Sarang lebah: sumber madu yang dijaga. Pemain boleh mengetuk sarang
## (sentuh = harvest segera, kemudian setiap `sela_harvest` saat) untuk
## mengambil madu. Setiap ketukan menaikkan kemarahan koloni: pengawal
## keluar menyerang, dan ratu muncul bila madu hampir habis.

signal madu_habis

@export_group("Madu")
@export var madu_maks: int = 14
@export var madu_awal: int = 3
@export var sela_harvest: float = 1.0
## Bila madu tinggal sebanyak ini, ratu keluar mempertahankan sarang.
@export var madu_ratu_keluar: int = 2

@export_group("Pertahanan")
@export var scene_ratu: PackedScene
@export var masa_marah: float = 9.0

@export_group("Bunyi")
@export var sela_dengung: float = 4.5
## Nama bunyi dengung sarang. Setiap koloni guna bunyi sendiri, jadi
## mendengar dengung sudah cukup untuk tahu koloni mana yang dekat.
@export var bunyi_dengung: String = "lebah"
@export var bunyi_amaran: String = "lebah_amaran"
@export var bunyi_ratu: String = "ratu"
@export var bunyi_habis: String = "pecah"

var madu: int = 0
var marah: float = 0.0
var ratu_keluar: bool = false
var habis: bool = false
## Sarang pasif semasa seluruh koloni mati (timer respawn 5 minit).
var pasif: bool = false
## Baki masa respawn terakhir yang dipaparkan (disiarkan server kepada klien).
var masa_respawn: float = 0.0

var _masa: float = 0.0
var _pemain_di_dalam: bool = false
var _pemain_harvest: Node2D = null
var _alat_sedia: bool = false
var _masa_dengung: float = 0.0
var _label_pemasa: Label = null
var _skala_asal: Vector2 = Vector2.ONE

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")


func _klien_mp() -> bool:
	return NetworkManager.aktif and not NetworkManager.mod_server


func _mod_server() -> bool:
	return NetworkManager.mod_server


func _ready() -> void:
	add_to_group("SarangLebah")
	madu = madu_awal
	if sprite:
		_skala_asal = sprite.scale
	_masa_dengung = randf_range(1.0, sela_dengung)
	_bina_pemasa()
	if _klien_mp():
		# Klien multiplayer: sarang visual sahaja. State datang dari server
		# melalui snapshot/kesan; jangan harvest, jangan proses degung/marah.
		set_process(false)
		collision_layer = 0
		collision_mask = 0
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		return
	if _mod_server():
		# Server: sentuhan pemain diurus melalui mesej sarang_harvest, bukan
		# collision proksi (elak harvest berganda/automatik tanpa permit).
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
		return
	body_entered.connect(_on_masuk)
	area_entered.connect(_on_masuk)
	body_exited.connect(_on_keluar)
	area_exited.connect(_on_keluar)


func _process(delta: float) -> void:
	if _klien_mp():
		return
	marah = maxf(marah - delta, 0.0)

	# Dengung koloni yang bekerja di dalam sarang.
	_masa_dengung -= delta
	if _masa_dengung <= 0.0:
		_masa_dengung = sela_dengung + randf_range(-1.2, 1.8)
		if not habis:
			Sfx.mainkan_di(bunyi_dengung, global_position, -26.0, 0.8)

	if _pemain_di_dalam:
		if _pemain_harvest == null or not is_instance_valid(_pemain_harvest):
			_pemain_di_dalam = false
			_pemain_harvest = null
			_alat_sedia = false
			_masa = 0.0
		elif not EquipSenjataRef.boleh_aksi_tangan(_pemain_harvest, "harvest"):
			_alat_sedia = false
			_masa = 0.0
		elif SuluhanRef.aksi_disekat_gelap(_pemain_harvest, global_position, self):
			_alat_sedia = false
			_masa = 0.0
			SuluhanRef.tunjuk_tolak(_pemain_harvest, "harvest", global_position)
		elif not habis:
			if not _alat_sedia:
				_alat_sedia = true
				_masa = 0.0
				harvest()
			else:
				_masa += delta
				var guna_alat: bool = EquipSenjataRef.tangan_untuk_aksi(_pemain_harvest, "harvest") != ""
				var sela: float = EquipSenjataRef.sela_aksi(sela_harvest, guna_alat)
				if _masa >= sela:
					_masa = 0.0
					harvest()



# Satu kutipan madu. Dipanggil oleh pemain (sentuh) atau oleh lebah pekerja
# yang menghantar nektar (tambah_madu).
func harvest() -> void:
	if _klien_mp():
		return
	if habis:
		return
	if madu <= 0:
		_habis()
		return
	var pemain_kapak: Node = _pemain_harvest
	if pemain_kapak == null or not is_instance_valid(pemain_kapak):
		for p in get_tree().get_nodes_in_group("Player"):
			if is_instance_valid(p) and bool(p.get_meta("local", true)):
				pemain_kapak = p
				break
	if pemain_kapak != null and is_instance_valid(pemain_kapak):
		if pemain_kapak is Node2D and SuluhanRef.aksi_disekat_gelap(pemain_kapak as Node2D, global_position, self):
			SuluhanRef.tunjuk_tolak(pemain_kapak as Node2D, "harvest", global_position)
			_alat_sedia = false
			_masa = 0.0
			return
		var tangan: String = EquipSenjataRef.tangan_untuk_aksi(pemain_kapak, "harvest")
		if tangan != "":
			DurabilityRef.kurangkan_alat(pemain_kapak, tangan, 1)
	madu -= 1
	marah = masa_marah
	Sfx.mainkan_di("madu", global_position, -7.0)
	_denyut()
	_semak_ratu()
	if madu <= 0:
		_habis()


# Lebah pekerja menyimpan nektar ke dalam sarang.
func tambah_madu(banyak: int) -> void:
	if habis:
		return
	madu = mini(madu + maxi(banyak, 0), madu_maks)


func ada_marah() -> bool:
	if pasif:
		return false
	return marah > 0.0


## Koloni dibangunkan (ada lebah ditembak): sarang marah serta-merta,
## melahirkan seorang pengawal, dan berdengung sebagai amaran.
func bangunkan(masa: float = 10.0) -> void:
	if _klien_mp() or habis or pasif:
		return
	marah = maxf(marah, masa)
	Sfx.mainkan_di(bunyi_amaran, global_position, -8.0)


## Koloni tenang: berhenti melahirkan pengawal dan berhenti menyerang.
## Dipanggil lebah yang patah balik (lihat Lebah._patah_balik).
func tenang() -> void:
	marah = 0.0


func baki_madu() -> int:
	return madu


## Sarang pasif: tiada amaran, tiada serangan. Timer respawn dipaparkan.
func set_pasif(nilai: bool) -> void:
	pasif = nilai
	marah = 0.0
	if _label_pemasa != null:
		_label_pemasa.visible = nilai


## Kemas kini teks timer respawn (baki saat).
func paparkan_pemasa(baki: float) -> void:
	masa_respawn = maxf(baki, 0.0)
	if _label_pemasa == null:
		return
	var saat: int = int(ceilf(maxf(baki, 0.0)))
	_label_pemasa.text = "%02d:%02d" % [saat / 60, saat % 60]


func _bina_pemasa() -> void:
	_label_pemasa = Label.new()
	_label_pemasa.name = "PemasaRespawn"
	# Terletak betul-betul di atas badan sarang, bukan melayang jauh di atasnya.
	_label_pemasa.position = Vector2(-46.0, -54.0)
	_label_pemasa.custom_minimum_size = Vector2(92.0, 18.0)
	_label_pemasa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_pemasa.z_as_relative = false
	_label_pemasa.z_index = 20
	_label_pemasa.visible = false
	_label_pemasa.text = "05:00"
	_label_pemasa.add_theme_font_size_override("font_size", 18)
	_label_pemasa.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	_label_pemasa.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	_label_pemasa.add_theme_constant_override("outline_size", 5)
	add_child(_label_pemasa)


func _semak_ratu() -> void:
	if _klien_mp() or ratu_keluar or scene_ratu == null:
		return
	if madu > madu_ratu_keluar:
		return
	var ibu := get_parent()
	if ibu == null:
		return
	ratu_keluar = true
	var ratu = scene_ratu.instantiate()
	ibu.add_child(ratu)
	# Lahir di dalam sarang tetapi di sisi yang jauh daripada pemain, supaya
	# badan ratu tidak muncul tepat pada pemain dan menolaknya.
	var hala := Vector2.UP
	var pemain := get_tree().get_first_node_in_group("Player")
	if is_instance_valid(pemain):
		var jauh: Vector2 = global_position - pemain.global_position
		if jauh.length() > 1.0:
			hala = jauh.normalized()
	ratu.global_position = global_position + hala.rotated(randf_range(-0.6, 0.6)) * randf_range(24.0, 44.0)
	AnimasiMasukRef.mainkan(ratu, AnimasiMasukRef.JENIS_MOB_TERBANG)
	if ibu.has_method("daftar_ratu"):
		ibu.daftar_ratu(ratu)
	Sfx.mainkan_di(bunyi_ratu, global_position, -5.0)
	print("[SarangLebah] Ratu lebah keluar mempertahankan sarang!")


func _habis() -> void:
	if _klien_mp() or habis:
		return
	habis = true
	madu = 0
	if sprite:
		sprite.modulate = Color(0.62, 0.56, 0.5, 1.0)
	# Sarang habis dijarah: koloni mengamuk 30s, kemudian boleh tenang semula.
	marah = maxf(marah, 30.0)
	Sfx.mainkan_di(bunyi_habis, global_position, -6.0)
	_serpihan_madu()
	var drop := get_node_or_null("DropComponent")
	# Server beri 3 drop kepada pemain yang menghabiskan madu (lihat
	# server_lebah._lombong_sarang); DropComponent tempatan hanya singleplayer.
	if drop != null and drop.has_method("trigger_drop") and not _mod_server():
		var guna_alat: bool = true
		var p: Node = _pemain_harvest
		if p == null or not is_instance_valid(p):
			for calon in get_tree().get_nodes_in_group("Player"):
				if is_instance_valid(calon) and bool(calon.get_meta("local", true)):
					p = calon
					break
		if p != null and is_instance_valid(p):
			guna_alat = EquipSenjataRef.tangan_untuk_aksi(p, "harvest") != ""
		var jumlah_drop: int = EquipSenjataRef.jumlah_drop_untuk_aksi(3, guna_alat)
		for i in jumlah_drop:
			drop.trigger_drop()
	_semak_ratu()
	emit_signal("madu_habis")
	print("[SarangLebah] Madu habis; sarang tinggal rangka kosong.")


## Klien multiplayer: pakai state sarang rasmi daripada server.
func pakai_state_server(d: Dictionary) -> void:
	if not _klien_mp():
		return
	if d.has("madu"):
		madu = int(d.get("madu", madu))
	if d.has("marah"):
		marah = float(d.get("marah", marah))
	if d.has("ratu_keluar"):
		ratu_keluar = bool(d.get("ratu_keluar", ratu_keluar))
	if d.has("pasif"):
		pasif = bool(d.get("pasif", pasif))
	if d.has("habis"):
		var habis_baru := bool(d.get("habis", habis))
		if habis_baru != habis:
			habis = habis_baru
			if sprite:
				sprite.modulate = Color(0.62, 0.56, 0.5, 1.0) if habis else Color.WHITE
	if _label_pemasa != null:
		_label_pemasa.visible = pasif
	if d.has("masa_semua"):
		paparkan_pemasa(float(d.get("masa_semua", 0.0)))


func kesan_denyut_server() -> void:
	if _klien_mp() and not habis:
		_denyut()


func kesan_habis_server() -> void:
	if _klien_mp():
		_serpihan_madu()


# Sentuhan kecil pada sarang supaya setiap kutipan madu terasa.
func _denyut() -> void:
	if sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(sprite, "scale", _skala_asal * 1.06, 0.08)
	tw.parallel().tween_property(sprite, "modulate", Color(1.5, 1.35, 1.0, 1.0), 0.08)
	tw.tween_property(sprite, "scale", _skala_asal, 0.16)
	tw.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.16)


func _serpihan_madu() -> void:
	var ibu := get_parent()
	if ibu == null:
		return
	var bunga := CPUParticles2D.new()
	bunga.position = position
	bunga.amount = 18
	bunga.lifetime = 0.7
	bunga.one_shot = true
	bunga.explosiveness = 1.0
	bunga.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	bunga.emission_sphere_radius = 22.0
	bunga.direction = Vector2(0, -1)
	bunga.spread = 180.0
	bunga.gravity = Vector2.ZERO
	bunga.initial_velocity_min = 30.0
	bunga.initial_velocity_max = 90.0
	bunga.scale_amount_min = 0.6
	bunga.scale_amount_max = 1.6
	bunga.color = Color(1.0, 0.78, 0.3, 0.95)
	ibu.add_child(bunga)
	bunga.emitting = true
	bunga.finished.connect(bunga.queue_free)


func _on_masuk(target: Node2D) -> void:
	if not _ialah_pemain(target) or _pemain_di_dalam:
		return
	_pemain_di_dalam = true
	_pemain_harvest = target
	_masa = 0.0
	_alat_sedia = EquipSenjataRef.boleh_aksi_tangan(target, "harvest")
	# Ketukan pertama serta-merta bila ada Pickaxe atau tangan kosong, sama
	# macam meteorit.
	if _alat_sedia:
		harvest()


func _on_keluar(target: Node2D) -> void:
	if _ialah_pemain(target):
		_pemain_di_dalam = false
		_pemain_harvest = null
		_alat_sedia = false
		_masa = 0.0


func _ialah_pemain(target: Node2D) -> bool:
	if target == null:
		return false
	# Pemain dalam kapal tidak boleh harvest. Dia kena turun dulu.
	if target.is_in_group("DalamKapal"):
		return false
	return target.is_in_group("Player") or target.name == "Player"
