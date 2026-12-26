extends Node

## Pelaksana animasi masuk satu objek. Ditambah sebagai anak sementara kepada
## objek yang di-spawn dan memadam dirinya selepas animasi tamat.
## Hanya mengubah rupa (modulate, skala/posisi sprite visual); collision, HP,
## AI dan harvest tidak disentuh. Modifikasi sprite dibuat dalam _process anak
## (selepas _process/_physics_process induk) supaya pose animasi mob sedia ada
## tidak hilang selepas animasi tamat.

const JENIS_METEORIT := "meteorit"

## Had bilangan emitter habuk aktif serentak (jimat Xogot).
const HAD_EMITTER_AKTIF: int = 6
static var _emitter_aktif: int = 0

var target: Node2D
var jenis: String = ""
var durasi: float = 0.45
var _masa: float = 0.0
var _warna_asal: Color = Color.WHITE
var _visual: Node2D = null
var _skala_asas: Vector2 = Vector2.ONE
var _pos_asas: Vector2 = Vector2.ZERO
var _skala_ditulis: Vector2 = Vector2(INF, INF)
var _pos_ditulis: Vector2 = Vector2(INF, INF)
var _faktor_awal: float = 0.82
var _naik_y: float = 0.0
var _guna_skala: bool = true
var _guna_fade: bool = true
var _bunyi: String = ""
var _db: float = -16.0
# Meteorit: fasa 0 = jatuh dari atas, fasa 1 = hentakan kecil selepas mendarat.
var _jatuh: bool = false
var _fasa: int = 0
var _tinggi_jatuh: float = 46.0
var _masa_jatuh: float = 0.32
var _jejak: Sprite2D = null


func siapkan(nod: Node2D, jenis_masuk: String, tempoh: float, pilihan: Dictionary,
		bunyi: String, db: float) -> void:
	target = nod
	jenis = jenis_masuk
	durasi = maxf(tempoh, 0.05)
	_bunyi = bunyi
	_db = db
	_faktor_awal = float(pilihan.get("faktor", -1.0))
	_naik_y = float(pilihan.get("naik_y", -1.0))
	_guna_skala = bool(pilihan.get("skala", true))
	_guna_fade = bool(pilihan.get("fade", true))
	_jatuh = jenis == JENIS_METEORIT
	if _faktor_awal < 0.0:
		_faktor_awal = _faktor_lalai(jenis)
	if _naik_y < 0.0:
		_naik_y = _naik_lalai(jenis)


func _faktor_lalai(j: String) -> float:
	match j:
		"mob_tanah": return 0.78
		"mob_terbang": return 0.72
		"ikan": return 0.80
		"semut": return 0.75
		"mayat", "tuai": return 0.78
		"meteorit": return 0.78
	return 0.82


func _naik_lalai(j: String) -> float:
	match j:
		"mob_tanah": return 7.0
		"mob_terbang": return 9.0
		"ikan": return 4.0
		"semut": return 3.0
		"mayat": return 4.0
	return 0.0


func _ready() -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	_warna_asal = target.modulate
	if _jatuh:
		_mula_jatuh()
	else:
		_mula_rupa()
	if _bunyi != "":
		Sfx.mainkan_di(_bunyi, target.global_position, _db)


func _mula_rupa() -> void:
	if _guna_fade:
		target.modulate = Color(_warna_asal.r, _warna_asal.g, _warna_asal.b, 0.0)
	_visual = _cari_visual(target)
	if _visual != null:
		_skala_asas = _visual.scale
		if _naik_y > 0.0:
			_pos_asas = _visual.position


func _mula_jatuh() -> void:
	_visual = _cari_visual(target)
	if _visual != null:
		_skala_asas = _visual.scale
		_pos_asas = _visual.position
	if _guna_fade:
		target.modulate = Color(_warna_asal.r, _warna_asal.g, _warna_asal.b, 0.25)
	# Surih jatuh: salinan sprite pudar sedikit di belakang batu sebenar.
	var asal := _visual as Sprite2D
	if asal != null and asal.texture != null:
		var j := Sprite2D.new()
		j.name = "JejakMeteorit"
		j.texture = asal.texture
		j.hframes = asal.hframes
		j.vframes = asal.vframes
		j.frame = asal.frame
		j.offset = asal.offset
		j.rotation = asal.rotation
		j.scale = asal.scale * 0.9
		j.position = asal.position + Vector2(0.0, -10.0)
		j.modulate = Color(1.0, 0.9, 0.72, 0.45)
		target.add_child(j)
		_jejak = j


func _cari_visual(nod: Node) -> Node2D:
	if nod is Sprite2D:
		return nod as Node2D
	var s := nod.get_node_or_null("Sprite2D")
	if s is Node2D:
		return s as Node2D
	for c in nod.get_children():
		if c is Sprite2D:
			return c as Node2D
	return null


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	if _jatuh and _fasa == 0:
		_masa += delta
		var tj: float = clampf(_masa / maxf(_masa_jatuh, 0.05), 0.0, 1.0)
		var ej: float = tj * tj
		if _visual != null and is_instance_valid(_visual):
			_naik_y = -_tinggi_jatuh
			_terap_skala(lerpf(0.78, 1.0, ej))
			_terap_posisi(ej)
		if _jejak != null and is_instance_valid(_jejak):
			_jejak.modulate.a = lerpf(0.5, 0.0, tj)
			_jejak.position = _pos_asas + Vector2(0.0, -18.0 * (1.0 - tj) - 8.0)
		if _guna_fade:
			target.modulate = Color(_warna_asal.r, _warna_asal.g, _warna_asal.b,
				_warna_asal.a * lerpf(0.25, 1.0, ej))
		if tj < 1.0:
			return
		_tamat_jatuh()
	_masa += delta
	var t: float = clampf(_masa / maxf(durasi, 0.01), 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - t, 3.0)
	if _guna_fade:
		target.modulate = Color(_warna_asal.r, _warna_asal.g, _warna_asal.b, _warna_asal.a * e)
	if _visual != null and is_instance_valid(_visual):
		if _naik_y > 0.0:
			_terap_posisi(e)
		if _guna_skala:
			_terap_skala(lerpf(_faktor_awal, 1.0, e))
	if t >= 1.0:
		_selesai()


func _terap_skala(faktor: float) -> void:
	var sk: Vector2 = _visual.scale
	if sk != _skala_ditulis:
		_skala_asas = sk
	_visual.scale = _skala_asas * faktor
	_skala_ditulis = _visual.scale


func _terap_posisi(e: float) -> void:
	var kp: Vector2 = _visual.position
	if kp != _pos_ditulis:
		_pos_asas = kp
	var np: Vector2 = _pos_asas + Vector2(0.0, _naik_y * (1.0 - e))
	_visual.position = np
	_pos_ditulis = np


func _tamat_jatuh() -> void:
	_fasa = 1
	_masa = 0.0
	durasi = 0.18
	_faktor_awal = 0.92
	_naik_y = 0.0
	_guna_fade = false
	if _jejak != null and is_instance_valid(_jejak):
		_jejak.queue_free()
	_jejak = null
	if target != null and is_instance_valid(target):
		_cipta_habuk(target.global_position, target)


func _exit_tree() -> void:
	if _jejak != null and is_instance_valid(_jejak):
		_jejak.queue_free()
	_jejak = null


func _selesai() -> void:
	if target != null and is_instance_valid(target):
		if _warna_asal.a != 1.0 or _guna_fade:
			target.modulate = _warna_asal
		if _visual != null and is_instance_valid(_visual):
			if _guna_skala and _visual.scale.distance_to(_skala_ditulis) < 0.0001:
				_visual.scale = _skala_asas
			if _naik_y > 0.0 and _visual.position.distance_to(_pos_ditulis) < 0.0001:
				_visual.position = _pos_asas
		target.remove_meta("masuk_dijalankan")
	queue_free()


## Habuk jatuh meteorit: satu letupan zarah ringan (one-shot) dan dikira dalam
## had emitter aktif global. Tiada tekstur; zarah guna segi empat lalai Godot.
static func _cipta_habuk(pos: Vector2, ibu: Node) -> void:
	if ibu == null or not is_instance_valid(ibu) or not ibu.is_inside_tree():
		return
	if _emitter_aktif >= HAD_EMITTER_AKTIF:
		return
	_emitter_aktif += 1
	var b := CPUParticles2D.new()
	b.name = "HabukMasuk"
	b.amount = 9
	b.lifetime = 0.42
	b.one_shot = true
	b.explosiveness = 0.92
	b.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = 10.0
	b.direction = Vector2(0, -1)
	b.spread = 140.0
	b.gravity = Vector2(0, -8.0)
	b.initial_velocity_min = 18.0
	b.initial_velocity_max = 46.0
	b.scale_amount_min = 0.6
	b.scale_amount_max = 1.4
	b.color = Color(0.78, 0.72, 0.62, 0.75)
	ibu.add_child(b)
	b.global_position = pos
	b.emitting = true
	var sudah := [false]
	var lepas := func() -> void:
		if sudah[0]:
			return
		sudah[0] = true
		_emitter_aktif = maxi(0, _emitter_aktif - 1)
	b.finished.connect(lepas)
	b.tree_exiting.connect(lepas)
	var pokok := b.get_tree()
	if pokok != null:
		pokok.create_timer(1.0).timeout.connect(b.queue_free)


## Untuk ujian: bilangan emitter habuk yang masih aktif.
static func emitter_aktif() -> int:
	return _emitter_aktif
