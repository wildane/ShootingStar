extends StaticBody2D

## Turret: perabot pertahanan bersaiz satu jubin lantai. Ia menembak sendiri
## raider/husk yang masuk jarak tembak, jadi pemain tak perlu tekan apa-apa.
## Sama macam perabot lain, ia boleh dirobohkan, dibaiki, diserang raider
## (kumpulan "Furniture") dan disimpan bersama pangkalan.

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
const DialogSahkan := preload("res://scene/ui/DialogSahkan.gd")
const REPAIR := preload("res://scene/level_3/build_system/RepairStruktur.gd")
const PANEL_REPAIR := preload("res://scene/level_3/build_system/PanelRepair.gd")
const PELURU := preload("res://scene/WeaponAttachment/Drone/DroneBullet.tscn")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const PowerGridRef := preload("res://scene/level_3/build_system/PowerInverter/PowerGrid.gd")

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var area_penderia: Area2D = get_node_or_null("Area2D")

@onready var menu_ui = get_node_or_null("CanvasLayer/MenuUI")
@onready var label_status = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/LabelStatus")
@onready var butang_tutup = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonTutup")
@onready var butang_demolish = get_node_or_null("CanvasLayer/MenuUI/VBoxContainer/HBoxContainer/ButtonDemolish")

@export_category("Sistem Tembakan")
## Jarak maksimum turret mula menembak (unit dunia).
@export var jarak_tembak: float = 200.0
## Jeda antara dua tembakan (saat).
@export var sela_tembakan: float = 2.0
## Kerosakan setiap peluru.
@export var kerosakan: float = 2.0
## Kelajuan laras berpusing ke arah musuh (rad/s).
@export var kelajuan_pusing: float = 10.0
## Layer yang menghalang garis tembakan: dinding/pintu (2) dan persekitaran/
## meteorit (8). Sama macam dron, turret tidak boleh menembak musuh di
## sebaliknya kerana peluru akan pecah pada meteorit itu.
@export_flags_2d_physics var lapisan_penghalang: int = 2 | 8

@export_category("Ketahanan")
## HP turret: raider perlu 15 serangan lendir untuk memusnahkannya.
@export var hp_maks: int = 15

@export_category("Sistem Kuasa")
## Kuasa yang diperlukan untuk turret berfungsi (W). Mesti dibekalkan oleh
## Power Inverter melalui PowerGrid; tanpa kuasa turret tidak menembak.
@export var power_required: float = 200.0
var has_power: bool = false
var inverter_pembekal: Node2D = null

## Sela semakan sasaran (saat) supaya carian tidak dibuat setiap frame.
const SELA_CARI: float = 0.15
## Sela minimum antara dua klik pada perabot (saat).
const SELA_MASA_MINIMUM: float = 0.2

var sasaran: Node2D = null
var player_dekat: bool = false
var masa_ketikan_terakhir: float = 0.0

var _jeda: float = 0.0
var _masa_cari: float = 0.0
# Skala sprite asal (sentakan tembakan kembali ke saiz ini).
var _skala_asal: Vector2 = Vector2.ONE
# Panel baiki di atas butang menu (kelihatan hanya bila turret rosak).
var _panel_repair = null
# Klien multiplayer: turret cermin, AI/tembakan dijalankan server sahaja.
var _mp_klien: bool = false
var _mp_rot_sasaran: float = 0.0
var _mp_rot_ada: bool = false
var _mp_ada_sasaran: bool = false

func _ready() -> void:
	add_to_group("Furniture")
	add_to_group("Turret")

	if area_penderia:
		area_penderia.input_pickable = true
		area_penderia.body_entered.connect(_on_body_entered)
		area_penderia.body_exited.connect(_on_body_exited)
		# Laluan input_event Area2D tidak disambung: _input sahaja (satu laluan).

	if menu_ui:
		menu_ui.hide()
		TemaPerabot.pasang(menu_ui)
	if butang_tutup: butang_tutup.pressed.connect(_on_butang_tutup_pressed)
	if butang_demolish: butang_demolish.pressed.connect(_on_butang_demolish_pressed)

	# HP turret disimpan sebagai meta yang dibaca oleh Raider dan RepairStruktur.
	set_meta("hp_sasaran_maks", hp_maks)
	set_meta("hp_serangan", hp_maks)

	if sprite:
		_skala_asal = sprite.scale
	_bina_panel_repair()
	_kemas_kini_warna_visual()
	_kemas_kini_label_status()
	# Daftar dengan grid kuasa: Power Inverter yang menghidupkan turret.
	PowerGridRef.daftar_perabot(self)
	# Multiplayer klien: jangan jalankan AI/tembakan tempatan; state datang
	# daripada server melalui snapshot/kesan turret_state.
	if NetworkManager.aktif and not NetworkManager.mod_server:
		_mp_klien = true
		set_physics_process(false)
		sasaran = null

func _process(delta: float) -> void:
	if _mp_klien and sprite and _mp_rot_ada:
		sprite.global_rotation = lerp_angle(
			sprite.global_rotation, _mp_rot_sasaran, clampf(20.0 * delta, 0.0, 1.0))

func _exit_tree() -> void:
	PowerGridRef.nyahdaftar_perabot(self)

func _physics_process(delta: float) -> void:
	if _mp_klien:
		return
	if not has_power:
		# Tiada kuasa: turret tidak menembak dan tiada sasaran dikunci.
		sasaran = null
		_kemas_kini_label_status()
		return

	if _jeda > 0.0:
		_jeda -= delta

	_masa_cari -= delta
	if _masa_cari <= 0.0:
		_masa_cari = SELA_CARI
		sasaran = _cari_sasaran()
		_kemas_kini_label_status()

	if not is_instance_valid(sasaran):
		return

	# Laras sentiasa menghala ke musuh terdekat yang sah.
	if sprite:
		var sudut: float = (sasaran.global_position - global_position).angle()
		sprite.global_rotation = lerp_angle(
			sprite.global_rotation, sudut, clampf(kelajuan_pusing * delta, 0.0, 1.0))

	if _jeda <= 0.0:
		_tembak(sasaran)
		_jeda = sela_tembakan

# Musuh terdekat dalam jarak tembak yang ada garis tembakan lurus.
func _cari_sasaran() -> Node2D:
	var terbaik: Node2D = null
	var jarak_terbaik: float = jarak_tembak
	for musuh in get_tree().get_nodes_in_group("enemy"):
		if not (musuh is Node2D) or not is_instance_valid(musuh):
			continue
		# Musuh yang sedang mati tidak perlu ditembak lagi.
		if musuh.get("is_dying") == true or musuh.get("sedang_mati") == true:
			continue
		# Mob NEUTRAL tidak ditembak automatik oleh turret sama seperti dron
		# dan kapal. Ia jadi sasaran selepas pemain menekan ikon tembak.
		if not JenisMob.boleh_tembak_auto(musuh):
			continue
		var jarak: float = global_position.distance_to(musuh.global_position)
		if jarak > jarak_terbaik:
			continue
		if not _garis_tembakan_clear(musuh):
			continue
		jarak_terbaik = jarak
		terbaik = musuh
	return terbaik

# Ray dari turret ke musuh: dinding/pintu dan meteorit menghentikannya.
func _garis_tembakan_clear(musuh: Node2D) -> bool:
	var ruang := get_world_2d().direct_space_state
	if ruang == null:
		return true
	var query := PhysicsRayQueryParameters2D.create(global_position, musuh.global_position)
	query.collision_mask = lapisan_penghalang
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [get_rid()]
	return ruang.intersect_ray(query).is_empty()

func _tembak(musuh: Node2D) -> void:
	if PELURU == null or not is_instance_valid(musuh):
		return
	# Multiplayer server: peluru disimulasikan server; klien menerima kesan
	# turret_shot/peluru/hit melalui siaran server (bunyi tembakan sekali).
	if NetworkManager.mod_server:
		var srv := get_tree().get_first_node_in_group("ServerUtama")
		if srv != null and srv.has_method("_turret_tembak"):
			srv.call("_turret_tembak", self, musuh)
			Sfx.mainkan_di("tembakan", global_position, -8.0)
			_kesan_tembakan()
			return
	var peluru = PELURU.instantiate()
	if peluru == null:
		return
	# Peluru turret ikut lapisan kawasan penciptanya (lalai 0: luar/atas bumbung).
	peluru.set_meta(LapisanRef.META_ID_LAPISAN, LapisanRef.id_pencipta_entiti(self))
	get_tree().current_scene.add_child(peluru)
	var arah: Vector2 = (musuh.global_position - global_position).normalized()
	if arah == Vector2.ZERO:
		arah = Vector2.RIGHT.rotated(sprite.global_rotation if sprite else 0.0)
	if peluru is Node2D:
		# Peluru mula di luar badan turret supaya ia tidak terus kena badan
		# sendiri (badan turret berada pada layer halangan yang sama macam dinding).
		peluru.global_position = global_position + arah * 12.0
		peluru.global_rotation = arah.angle()
	# Jaring keselamatan: peluru ini tidak boleh kena turret yang menembaknya.
	if peluru.has_method("add_collision_exception_with"):
		peluru.add_collision_exception_with(self)
	if "damage" in peluru:
		peluru.damage = kerosakan
	# Peluru hilang bila sampai hujung jarak turret ini.
	if "max_range" in peluru:
		peluru.max_range = jarak_tembak
	Sfx.mainkan_di("tembakan", global_position, -8.0)
	_kesan_tembakan()

# Sentakan kecil pada sprite supaya tembakan terasa.
func _kesan_tembakan() -> void:
	if sprite == null:
		return
	var tween := create_tween()
	tween.tween_property(sprite, "scale", _skala_asal * 0.86, 0.04)
	tween.tween_property(sprite, "scale", _skala_asal, 0.06)

func _kemas_kini_label_status() -> void:
	if label_status == null:
		return
	if not has_power:
		label_status.text = "Power: OFF"
		label_status.modulate = Color(1.0, 0.4, 0.4)
		return
	if is_instance_valid(sasaran):
		label_status.text = "Target: locked"
		label_status.modulate = Color(1.0, 0.55, 0.4)
	else:
		label_status.text = "Scanning for enemies"
		label_status.modulate = Color(0.6, 0.8, 0.9)

# Panel baiki: bahan repair + butang Repair di atas butang tutup/demolish.
func _bina_panel_repair() -> void:
	if menu_ui == null:
		return
	var vbox := menu_ui.get_node_or_null("VBoxContainer")
	if vbox == null:
		return
	_panel_repair = PANEL_REPAIR.new()
	vbox.add_child(_panel_repair)
	vbox.move_child(_panel_repair, 1)
	_panel_repair.sediakan(self)
	_panel_repair.selesai_baiki.connect(_segarkan_repair)

func _segarkan_repair() -> void:
	if is_instance_valid(_panel_repair):
		_panel_repair.segarkan()

# ---- State turret daripada server (klien multiplayer) ----
func _pakai_keadaan_server(rot: float, kuasa: bool, ada_sasaran: bool) -> void:
	if not _mp_klien:
		return
	_mp_rot_sasaran = rot
	_mp_rot_ada = true
	_mp_ada_sasaran = ada_sasaran
	if has_power != kuasa:
		has_power = kuasa
		if not kuasa:
			inverter_pembekal = null
		_kemas_kini_warna_visual()
	if label_status == null:
		return
	if not has_power:
		label_status.text = "Power: OFF"
		label_status.modulate = Color(1.0, 0.4, 0.4)
	elif _mp_ada_sasaran:
		label_status.text = "Target: locked"
		label_status.modulate = Color(1.0, 0.55, 0.4)
	else:
		label_status.text = "Scanning for enemies"
		label_status.modulate = Color(0.6, 0.8, 0.9)

# ---- Sistem kuasa (dipanggil oleh PowerInverter) ----
func set_power_status(status_elektrik: bool, pembekal: Node2D = null) -> void:
	var pembekal_baru: Node2D = inverter_pembekal
	if status_elektrik:
		pembekal_baru = pembekal
	else:
		if inverter_pembekal == pembekal or pembekal == null:
			pembekal_baru = null
	if has_power == status_elektrik and inverter_pembekal == pembekal_baru:
		return
	has_power = status_elektrik
	inverter_pembekal = pembekal_baru
	if not has_power:
		sasaran = null
	_kemas_kini_warna_visual()
	_kemas_kini_label_status()

# Sprite diredupkan bila tiada kuasa supaya jelas turret tidak aktif.
func _kemas_kini_warna_visual() -> void:
	if sprite == null:
		return
	if has_power:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		sprite.modulate = Color(0.5, 0.5, 0.5, 1.0)

# ---- Penderia player ----
func _on_body_entered(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = true

func _on_body_exited(body: Node2D):
	if body is CharacterBody2D:
		player_dekat = false
		if menu_ui: menu_ui.hide()

# =========================
# Klik mouse pada PC
# =========================
# AstroStateMachine menandakan klik kiri sebagai "handled", jadi physics
# picking Area2D tidak pernah mencetus input_event perabot. _input berjalan
# lebih awal, jadi klik dihantar sebagai sentuhan maya (sama macam perabot lain).
func _input(event: InputEvent) -> void:
	# Satu laluan input sahaja: sentuhan sebenar atau tetikus sebenar. Tetikus
	# tiruan daripada sentuhan ditolak, jadi satu ketukan tidak menjadi dua.
	var pos := KetukanDunia.posisi_ketukan(event)
	if pos == Vector2.INF:
		return
	# Konsol hanya boleh diakses bila pemain berjalan kaki, bukan dari dalam kapal.
	if not KetukanDunia.pemain_berjalan_kaki(self):
		return
	if not player_dekat or area_penderia == null:
		return
	var kawalan := get_viewport().gui_get_hovered_control()
	if kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return
	if KunciMenuSentuh.dalam_menu(menu_ui, pos):
		return
	if not _klik_dalam_kawasan(pos):
		return
	var sentuhan := InputEventScreenTouch.new()
	sentuhan.index = 0
	sentuhan.position = pos
	sentuhan.pressed = true
	_on_area_input_event(get_viewport(), sentuhan, 0)
	get_viewport().set_input_as_handled()

func _klik_dalam_kawasan(pos_skrin: Vector2) -> bool:
	var titik: Vector2 = area_penderia.to_local(get_canvas_transform().affine_inverse() * pos_skrin)
	var ada_bentuk := false
	for anak in area_penderia.get_children():
		if anak is CollisionShape2D and anak.shape is RectangleShape2D:
			ada_bentuk = true
			var jejari: Vector2 = anak.shape.size * 0.5 + Vector2(2.0, 2.0)
			if Rect2(anak.position - jejari, jejari * 2.0).has_point(titik):
				return true
	if ada_bentuk:
		return false
	return titik.length() < 12.0

func _on_area_input_event(_viewport: Node, event: InputEvent, _shape_idx: int):
	var ada_sentuhan = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if ada_sentuhan and player_dekat and KetukanDunia.pemain_berjalan_kaki(self):
		# Satu tindakan bagi setiap bingkai: event kedua bagi ketukan sama ditelan.
		if not KetukanDunia.mula_tindakan():
			return
		if menu_ui:
			_kemas_kini_label_status()
			if menu_ui.visible:
				Sfx.mainkan("menu_tutup", -7.0)
			menu_ui.visible = !menu_ui.visible
			if menu_ui.visible:
				KunciMenuSentuh.kunci(menu_ui)
				Sfx.mainkan("menu_buka", -7.0)
				_segarkan_repair()
		get_viewport().set_input_as_handled()

func _on_butang_tutup_pressed():
	Sfx.mainkan("menu_tutup", -7.0)
	if menu_ui: menu_ui.hide()

# Kos bina sebenar (dipaparkan dalam kad rancangan dan dipulangkan semasa
# Demolish): 6 Basic Iron Ore + 3 Raw Silica + 2 Steel + 1 Cosmic Scale.
func kos_bina() -> Array:
	return [
		{"id": "item_0001", "nama": "Basic Iron Ore", "ikon": load("res://scene/Item/0001BasicIronOre/Image_959.png"), "scene_path": "res://scene/Item/0001BasicIronOre/0001BasicIronOre.tscn", "diperlukan": 6},
		{"id": "item_0003", "nama": "Raw Silica", "ikon": load("res://scene/Item/0003RawSilica/Image_495.png"), "scene_path": "res://scene/Item/0003RawSilica/0003RawSilica.tscn", "diperlukan": 3},
		{"id": "item_0009", "nama": "Steel", "ikon": load("res://scene/Item/0009Steel/Image_steel.png"), "scene_path": "res://scene/Item/0009Steel/Steel.tscn", "diperlukan": 2},
		{"id": "item_0007", "nama": "Cosmic Scale", "ikon": load("res://scene/Item/0007CosmicScale/Image_176.png"), "scene_path": "res://scene/Item/0007CosmicScale/0007CosmicScale.tscn", "diperlukan": 1},
	]

func _on_butang_demolish_pressed() -> void:
	# Tanya pengesahan dahulu; bahan baru dipulangkan selepas pemain sahkan.
	DialogSahkan.tanya(self, "DEMOLISH", "Demolish Turret?", "Demolish", _roboh_sekarang)

func _roboh_sekarang() -> void:
	# Multiplayer: hantar permintaan demolish ke server; server yang sahkan.
	if NetworkManager.aktif and not NetworkManager.mod_server:
		NetworkManager.send({"type": "turret_demolish", "x": global_position.x, "y": global_position.y})
		if menu_ui:
			menu_ui.hide()
		return
	# Turret yang rosak dirobohkan tanpa pulangan bahan langsung.
	if not REPAIR.rosak(self):
		BahanBinaan.pulangkan(self)
	player_dekat = false
	if sprite:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	PowerGridRef.nyahdaftar_perabot(self)
	# Bunyi roboh siap yang sama macam nyahbina: perabot runtuh berkecai.
	Sfx.mainkan_di("roboh_siap", global_position, -3.0)
	queue_free()
