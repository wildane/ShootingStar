extends Area2D

## Tangga TheAquaHusk: trigger interaksi pada bumbung (Go down) dan di lantai
## bawah (Go up). Animasi gaya doorway: input dikunci, pemain auto gerak masuk
## mulut tangga ~0.15 s, fade hitam ~0.2 s, tukar ID lapisan + posisi, fade
## keluar ~0.2 s, input dibuka. Semasa transisi pemain tidak boleh disasarkan
## atau dicederakan mob (meta sedang_transisi).

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")

@export var aksi: String = "turun" # "turun" atau "naik"
@export var id_semasa: int = 0
@export var id_tujuan: int = 1
@export var teks: String = "Go down"
@export var titik_sasaran: NodePath = ^""
@export var jarak_interaksi: float = 42.0

const TRAPDOOR_BUMBUNG: Texture2D = preload("res://scene/Area/TheAquaHusk/trapdoor_blend_B.webp")
const TANGGA_BLEND_SHADER: Shader = preload("res://scene/Area/TheAquaHusk/TanggaBlend.gdshader")
## Saiz paparan trapdoor bumbung (visual sahaja; trigger kekal 44x44).
const TRAPDOOR_SAIZ: Vector2 = Vector2(16.0, 16.0)
const TANGGA_CAGE: Texture2D = preload("res://scene/Area/TheAquaHusk/tangga_cage_bawah.webp")
## Paparan cage tangga bawah muat dalam kotak 16x16 px, nisbah aset dikekalkan.
const TANGGA_CAGE_LEBAR: float = 16.0
## Pusat sprite dianjak ke kanan dari trigger supaya bracket kanan asset duduk
## rapat pada dinding kanan dalam lantai bawah (x~321).
const TANGGA_CAGE_OFFSET: Vector2 = Vector2(10.8, 0.0)

const MASA_GERAK_MULUT: float = 0.15
const MASA_FADE: float = 0.2
const JARAK_MULUT: float = 12.0
const KUNCI_ULANG: float = 0.35
## Arah hadap dunia sebenar semasa masuk/keluar tangga: turun menghadap
## bawah, naik menghadap atas. SpriteBase menghadap bawah pada 0°, jadi sudut
## sprite mengikut arah ini (SpriteBase 0° = bawah, PI = atas).
const SUDUT_HADAP_TURUN: float = 0.0
const SUDUT_HADAP_NAIK: float = PI

## Kawasan tap/klik mesra sentuh: meliputi sprite tangga dan teks prompt
## (termasuk petua "F / Tap") supaya teks yang dilihat boleh terus disentuh.
const KLIK_KIRI: float = -42.0
const KLIK_ATAS: float = -48.0
const KLIK_KANAN: float = 42.0
const KLIK_BAWAH: float = 32.0

var _pemain_dekat: Node2D = null
var _label: Label = null
var _petua: Label = null
var _sprite: Sprite2D = null
var _kunci: float = 0.0
var _sedang_animasi: bool = false
var _giliran: int = 0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	input_pickable = false
	add_to_group("TanggaAqua")
	add_to_group("TanggaTurunAqua" if aksi == "turun" else "TanggaNaikAqua")
	_bina_visual()
	_bina_label()
	set_process(true)


func _bina_material_blend() -> ShaderMaterial:
	var bahan := ShaderMaterial.new()
	bahan.shader = TANGGA_BLEND_SHADER
	bahan.set_shader_parameter("alpha_feather_min", 0.20)
	bahan.set_shader_parameter("alpha_feather_max", 0.72)
	bahan.set_shader_parameter("bayang_ao", 0.55)
	bahan.set_shader_parameter("multiply_strength", 0.38)
	bahan.set_shader_parameter("overlay_strength", 0.24)
	bahan.set_shader_parameter("shadow_radius_texel", 24.0)
	return bahan


func _bina_visual() -> void:
	# "turun" = trapdoor pandangan atas 16x16 di tengah trigger TanggaBumbung.
	# "naik" = cage tangga pandangan atas 16x16, bracket rapat dinding kanan.
	_sprite = Sprite2D.new()
	_sprite.name = "SpriteTangga"
	if aksi == "turun":
		_sprite.texture = TRAPDOOR_BUMBUNG
		var saiz_teks: Vector2 = _sprite.texture.get_size()
		if saiz_teks.x > 0.0 and saiz_teks.y > 0.0:
			_sprite.scale = Vector2(TRAPDOOR_SAIZ.x / saiz_teks.x, TRAPDOOR_SAIZ.y / saiz_teks.y)
		_sprite.position = Vector2.ZERO
		_sprite.z_index = 50
	else:
		_sprite.texture = TANGGA_CAGE
		var saiz_cage: Vector2 = _sprite.texture.get_size()
		if saiz_cage.x > 0.0:
			_sprite.scale = Vector2.ONE * (TANGGA_CAGE_LEBAR / saiz_cage.x)
		_sprite.position = TANGGA_CAGE_OFFSET
		_sprite.z_index = 5
	_sprite.material = _bina_material_blend()
	add_child(_sprite)


func _bina_label() -> void:
	_label = Label.new()
	_label.name = "Prompt"
	_label.text = teks
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(-40.0, -34.0)
	_label.custom_minimum_size = Vector2(80.0, 16.0)
	_label.size = Vector2(80.0, 16.0)
	_label.z_index = 61
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_petua = Label.new()
	_petua.name = "Petua"
	_petua.text = "F / Tap"
	_petua.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_petua.add_theme_font_size_override("font_size", 9)
	_petua.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0, 1.0))
	_petua.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_petua.add_theme_constant_override("outline_size", 3)
	_petua.position = Vector2(-40.0, -19.0)
	_petua.custom_minimum_size = Vector2(80.0, 12.0)
	_petua.size = Vector2(80.0, 12.0)
	_petua.z_index = 61
	_petua.visible = false
	_petua.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_petua)


func _pemain_tempatan() -> Node2D:
	return PemainTempatanRef.cari(get_tree()) as Node2D


func dalam_jidar(pos_dunia: Vector2) -> bool:
	var r: Rect2 = Rect2(global_position - Vector2(22.0, 22.0), Vector2(44.0, 44.0))
	return r.has_point(pos_dunia)


## Benar bila titik dunia kena kawasan tap tangga (sprite + teks prompt).
func dalam_jidar_klik(pos_dunia: Vector2) -> bool:
	var kiri_atas: Vector2 = global_position + Vector2(KLIK_KIRI, KLIK_ATAS)
	return Rect2(kiri_atas, Vector2(KLIK_KANAN - KLIK_KIRI, KLIK_BAWAH - KLIK_ATAS)).has_point(pos_dunia)


func _boleh_interaksi(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	if bool(pemain.get_meta("sedang_transisi", false)):
		return false
	if LapisanRef.id_pemain(pemain) != id_semasa:
		return false
	return global_position.distance_to(pemain.global_position) <= jarak_interaksi


func _process(delta: float) -> void:
	if _kunci > 0.0:
		_kunci = maxf(_kunci - delta, 0.0)
	var pemain := _pemain_tempatan()
	_pemain_dekat = pemain if _boleh_interaksi(pemain) else null
	# Visual tangga ikut lapisan pemain: tangga bumbung (lubang) hanya di sisi
	# luar/bumbung ID 0; tangga lantai bawah hanya di sisi dalam ID 1.
	var lapisan_sama: bool = pemain != null and is_instance_valid(pemain) \
		and LapisanRef.id_pemain(pemain) == id_semasa
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.visible = lapisan_sama
	var tunjuk: bool = _pemain_dekat != null and not _sedang_animasi
	if _label != null and is_instance_valid(_label):
		_label.visible = tunjuk
	if _petua != null and is_instance_valid(_petua):
		_petua.visible = tunjuk


func _input(event: InputEvent) -> void:
	var pos_klik := Vector2(INF, INF)
	var tekan: bool = false
	if event is InputEventScreenTouch:
		tekan = (event as InputEventScreenTouch).pressed
		pos_klik = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tekan = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		pos_klik = mb.position
	if not tekan:
		return
	var pemain := _pemain_dekat
	if pemain == null or not _boleh_interaksi(pemain) or _kunci > 0.0 or _sedang_animasi:
		return
	if not is_inside_tree():
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	var dunia: Vector2 = get_canvas_transform().affine_inverse() * pos_klik
	if not dalam_jidar_klik(dunia):
		return
	get_viewport().set_input_as_handled()
	minta_interaksi(pemain)


## Dipanggil oleh klik/tap pada sprite tangga atau kekunci F.
func minta_interaksi(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	if _sedang_animasi or bool(pemain.get_meta("sedang_transisi", false)):
		return
	if _kunci > 0.0:
		return
	if not _boleh_interaksi(pemain):
		return
	if NetworkManager.aktif and not NetworkManager.mod_server:
		# MP klien: minta server sahkan; animasi bermula bila kesan server tiba.
		_kunci = 0.5
		NetworkManager.send({"type": "lapisan_kawasan", "aksi": aksi})
		return
	_kunci = KUNCI_ULANG
	var titik := get_node_or_null(titik_sasaran) as Node2D
	if titik == null:
		return
	await mainkan_transisi(pemain, id_tujuan, titik.global_position)


## Arah hadap dunia untuk aksi tangga ini (turun = bawah, naik = atas).
func arah_hadap() -> Vector2:
	return Vector2.DOWN if aksi == "turun" else Vector2.UP


## Sudut SpriteBase untuk arah hadap tangga (0° = bawah, PI = atas).
func sudut_hadap() -> float:
	return SUDUT_HADAP_TURUN if aksi == "turun" else SUDUT_HADAP_NAIK


## Selaraskan hadap pemain (dan kolider) dengan arah tangga. Dilakukan pada
## mula dan selepas pertukaran lapisan supaya SP/MP sama arah.
func _set_hadap(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var sudut: float = sudut_hadap()
	var base := pemain.get_node_or_null("SpriteBase") as Node2D
	if base != null:
		base.rotation = sudut
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
	if angkasa != null:
		# SpriteAngkasa menghadap atas pada 0°, jadi arah dunia terbalik.
		angkasa.rotation = PI if aksi == "turun" else 0.0
	var kolider := pemain.get_node_or_null("CollisionShape2D") as Node2D
	if kolider != null:
		kolider.rotation = sudut
	pemain.set_meta("arah_hadap", arah_hadap())


## Untuk ujian/panggilan terus: tukar ID tanpa animasi.
func laksana_segera(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain) or _sedang_animasi:
		return false
	if not _boleh_interaksi(pemain):
		return false
	var titik := get_node_or_null(titik_sasaran) as Node2D
	if titik == null:
		return false
	LapisanRef.tetapkan_id(pemain, id_tujuan)
	pemain.global_position = titik.global_position
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	_set_hadap(pemain)
	_kunci = KUNCI_ULANG
	return true


## Animasi penuh. Dipanggil SP terus, dan MP selepas server sahkan.
func mainkan_transisi(pemain: Node2D, id_baru: int, pos_sasaran: Vector2) -> void:
	if pemain == null or not is_instance_valid(pemain) or _sedang_animasi:
		return
	if not is_inside_tree():
		return
	_sedang_animasi = true
	_giliran += 1
	var giliran: int = _giliran
	pemain.set_meta("sedang_transisi", true)
	_kunci_input(pemain)
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		if sm.has_method("_kosongkan_semua_sentuhan"):
			sm.call("_kosongkan_semua_sentuhan")
		sm.set_process_input(false)
		sm.set_process_unhandled_input(false)
		sm.set_physics_process(false)
	pemain.set_physics_process(false)
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	_set_hadap(pemain)
	# Pemain masuk terus ke mulut tangga/trapdoor (posisi trigger), bukan
	# bergerak 12 px dari posisi rawak atau bergerak menjauhi tangga bila
	# sudah berdiri di atas trigger. Jika sudah di mulut, terus fade.
	var pos_mula: Vector2 = pemain.global_position
	var pos_mulut: Vector2 = global_position
	if pos_mula.distance_to(pos_mulut) > 0.05:
		var tw_masuk := create_tween()
		tw_masuk.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_masuk.tween_property(pemain, "global_position", pos_mulut, MASA_GERAK_MULUT)
		await tw_masuk.finished
		if not is_instance_valid(self) or not is_instance_valid(pemain) or giliran != _giliran:
			_buka_kunci_input(pemain)
			return
	var lapisan := _bina_fade()
	add_child(lapisan)
	var rect := lapisan.get_node("Fade") as ColorRect
	var tw_masuk_fade := create_tween()
	tw_masuk_fade.tween_property(rect, "color:a", 1.0, MASA_FADE)
	await tw_masuk_fade.finished
	if not is_instance_valid(self) or not is_instance_valid(pemain) or giliran != _giliran:
		if is_instance_valid(lapisan):
			lapisan.queue_free()
		_buka_kunci_input(pemain)
		return
	# Tukar ID lapisan, posisi dan hadap di puncak fade.
	LapisanRef.tetapkan_id(pemain, id_baru)
	pemain.global_position = pos_sasaran
	if pemain is CharacterBody2D:
		(pemain as CharacterBody2D).velocity = Vector2.ZERO
	_set_hadap(pemain)
	if pemain.has_method("_selaraskan_visual_dan_kolider"):
		pemain.call("_selaraskan_visual_dan_kolider")
	var tw_keluar := create_tween()
	tw_keluar.tween_property(rect, "color:a", 0.0, MASA_FADE)
	await tw_keluar.finished
	if is_instance_valid(lapisan):
		lapisan.queue_free()
	if not is_instance_valid(self) or not is_instance_valid(pemain):
		return
	_buka_kunci_input(pemain)
	pemain.remove_meta("sedang_transisi")
	_sedang_animasi = false
	_kunci = KUNCI_ULANG


func mainkan_transisi_server(pemain: Node2D, id_baru: int, pos_sasaran: Vector2) -> void:
	await mainkan_transisi(pemain, id_baru, pos_sasaran)


func _bina_fade() -> CanvasLayer:
	var lapisan := CanvasLayer.new()
	lapisan.name = "FadeTangga"
	lapisan.layer = 120
	var rect := ColorRect.new()
	rect.name = "Fade"
	rect.color = Color(0.0, 0.0, 0.0, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lapisan.add_child(rect)
	return lapisan


func _kunci_input(pemain: Node2D) -> void:
	pass


func _buka_kunci_input(pemain: Node2D) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.set_physics_process(true)
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_process_input(true)
		sm.set_process_unhandled_input(true)
		sm.set_physics_process(true)
