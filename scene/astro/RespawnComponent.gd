extends Node

@export_group("Respawn Configuration")
@export var respawn_position: Vector2 = PlatformSpawn.POSISI_SPAWN
## Kira detik butang Respawn sebelum ia boleh ditekan (saat).
@export var respawn_delay: float = 20.0

@export_group("Respawn Visual Settings")
## Dikekalkan untuk keserasian ujian lama; skrin gelap/fade dimatikan.
@export var fade_out_duration: float = 0.0
@export var fade_in_duration: float = 0.0

const MASA_KIRA_DETIK_RESPAWN: float = 20.0

@onready var player: CharacterBody2D = get_parent()

# Menyimpan rujukan komponen untuk diproses selepas butang ditekan
var _cached_health_component: Node = null
var _cached_target_sprite: Node2D = null
var _canvas_layer: CanvasLayer = null
var _black_screen: ColorRect = null
var _menu_container: VBoxContainer = null
var _respawn_button: Button = null  # Simpan rujukan butang ke global variable
var _death_label: Label = null
var _popup_panel: PanelContainer = null
var _input_blocker: Control = null

# 🛡️ PENGANWAL KESELAMATAN: Menghalang fungsi utama dipanggil bertindih
var _is_respawning: bool = false
var _sedang_respawn: bool = false
var _baki_kira_detik: float = 0.0
var _kira_detik_aktif: bool = false

func _ready() -> void:
	set_process(true)

func _process(delta: float) -> void:
	if not _kira_detik_aktif:
		return
	_baki_kira_detik = maxf(_baki_kira_detik - delta, 0.0)
	if _baki_kira_detik <= 0.0:
		_aktifkan_butang_respawn()
	else:
		_kemas_kini_teks_kira_detik()

func _kemas_kini_teks_kira_detik() -> void:
	if not is_instance_valid(_respawn_button):
		return
	var saat: int = maxi(int(ceil(_baki_kira_detik)), 0)
	_respawn_button.text = "Respawn in %ds" % saat

func _aktifkan_butang_respawn() -> void:
	_kira_detik_aktif = false
	_baki_kira_detik = 0.0
	if not is_instance_valid(_respawn_button):
		return
	_respawn_button.text = "Respawn"
	_respawn_button.disabled = false
	_respawn_button.focus_mode = Control.FOCUS_ALL

## Tutup pop-up dan hentikan kira detik (contoh bila server hidupkan pemain).
func tutup_popup_mati() -> void:
	_kira_detik_aktif = false
	_baki_kira_detik = 0.0
	_buang_popup()
	_is_respawning = false
	_sedang_respawn = false

func _buang_popup() -> void:
	if is_instance_valid(_canvas_layer):
		_canvas_layer.queue_free()
	_canvas_layer = null
	_black_screen = null
	_menu_container = null
	_respawn_button = null
	_death_label = null
	_popup_panel = null
	_input_blocker = null

func execute_player_respawn(health_component: Node, target_sprite: Node2D) -> void:
	if not is_instance_valid(player): return
	# 🛑 SEKATAN 1: Jika proses respawn sedang berjalan, abaikan panggilan baru
	if _is_respawning: return
	_is_respawning = true
	_sedang_respawn = false
	_tutup_mod_bina()
	# Semua punca kematian (bunuh/hunger/thirsty): keluar kapal serta-merta
	# guna logik exit sedia ada supaya kapal tidak lagi dikawal semasa mati.
	keluarkan_pemain_dari_kapal()
	if is_instance_valid(player) and player.has_method("reset_lapisan_kawasan"):
		player.call("reset_lapisan_kawasan")
	_kunci_kawalan_mati()
	
	# Simpan rujukan ke dalam cache pembolehubah
	_cached_health_component = health_component
	_cached_target_sprite = target_sprite
	
	# 1. CIPTA POP-UP MATI TERUS TANPA SKRIN GELAP ATAU FADE.
	_canvas_layer = CanvasLayer.new()
	# Di atas penghadang input UI mati (LapisanPanelUI) supaya butang Respawn
	# kekal boleh ditekan walaupun semua input GUI lain dikunci.
	_canvas_layer.layer = LapisanPanelUI.LAPIS_DIALOG

	# Penghadang input lutsinar (bukan skrin gelap): klik luar pop-up tidak
	# sampai ke dunia ketika pop-up terbuka.
	_input_blocker = Control.new()
	_input_blocker.name = "PenghadangInputMati"
	_input_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_input_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas_layer.add_child(_input_blocker)

	# Bekas pop-up di tengah skrin.
	_popup_panel = PanelContainer.new()
	_popup_panel.name = "PopupMati"
	_popup_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_popup_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_popup_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_popup_panel.custom_minimum_size = Vector2(230.0, 140.0)
	_popup_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var gaya := StyleBoxFlat.new()
	# Latar gelap lutsinar sikit (0.72) supaya dunia di belakang masih nampak
	# tanpa mengurangkan kontras teks merah "You Died".
	gaya.bg_color = Color(0.06, 0.07, 0.09, 0.72)
	gaya.border_color = Color(0.8, 0.15, 0.15, 1.0)
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(8)
	gaya.set_content_margin_all(16.0)
	_popup_panel.add_theme_stylebox_override("panel", gaya)
	_canvas_layer.add_child(_popup_panel)

	_menu_container = VBoxContainer.new()
	_menu_container.name = "MenuMati"
	_menu_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_container.add_theme_constant_override("separation", 20)
	_popup_panel.add_child(_menu_container)
	
	# Teks "You Died".
	_death_label = Label.new()
	_death_label.name = "LabelMati"
	_death_label.text = "You Died"
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.add_theme_font_size_override("font_size", 28)
	_death_label.add_theme_color_override("font_color", Color(0.9, 0.1, 0.1, 1.0))
	_menu_container.add_child(_death_label)
	
	# Satu butang besar Respawn dengan kira detik.
	_respawn_button = Button.new()
	_respawn_button.name = "ButangRespawn"
	_respawn_button.custom_minimum_size = Vector2(200.0, 56.0)
	_respawn_button.add_theme_font_size_override("font_size", 20)
	_respawn_button.disabled = true
	_respawn_button.focus_mode = Control.FOCUS_NONE
	_baki_kira_detik = maxf(respawn_delay, 0.0)
	_kemaskini_teks_dan_kira_detik_awal()
	_respawn_button.pressed.connect(_on_respawn_pressed)
	_menu_container.add_child(_respawn_button)
	
	# Masukkan keseluruhan UI ke dalam Scene Utama (tanpa fade).
	var ibu_ui: Node = get_tree().current_scene
	if ibu_ui == null:
		ibu_ui = player.get_parent() if is_instance_valid(player) else null
	if ibu_ui != null:
		ibu_ui.add_child(_canvas_layer)
	# Kira detik mula serta-merta; butang kekal disabled sehingga tamat.
	if _baki_kira_detik <= 0.0:
		_aktifkan_butang_respawn()
	else:
		_kira_detik_aktif = true
		_kemas_kini_teks_kira_detik()

func _kemaskini_teks_dan_kira_detik_awal() -> void:
	if not is_instance_valid(_respawn_button):
		return
	if _baki_kira_detik <= 0.0:
		_respawn_button.text = "Respawn"
		_respawn_button.disabled = false
		_respawn_button.focus_mode = Control.FOCUS_ALL
	else:
		_respawn_button.text = "Respawn in %ds" % maxi(int(ceil(_baki_kira_detik)), 0)

## Kunci semua kawalan pemain sepanjang pop-up mati terbuka.
func _kunci_kawalan_mati() -> void:
	if not is_instance_valid(player):
		return
	player.set_physics_process(false)
	player.set_process(false)
	if player is CharacterBody2D:
		(player as CharacterBody2D).velocity = Vector2.ZERO
		player.set_collision_layer_value(1, false)
		player.set_collision_mask_value(1, false)
	var sm = player.get_node_or_null("StateMachine")
	if sm != null:
		if sm.has_method("_kosongkan_semua_sentuhan"):
			sm.call("_kosongkan_semua_sentuhan")
		sm.set_process_input(false)
		sm.set_process_unhandled_input(false)
		sm.set_physics_process(false)

## Logik kongsi SP/MP: keluar dari kapal yang sedang dipandu sebelum respawn.
## Kapal berhenti mengikut pemain dan pemain dipulihkan (kumpulan, fizik,
## state machine) tanpa mengubah posisi; pemanggil tetapkan posisi respawn.
func keluarkan_pemain_dari_kapal() -> void:
	if not is_instance_valid(player) or not is_inside_tree():
		return
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal):
			continue
		if bool(kapal.get("_dipandu")) and kapal.get("_pemain") == player \
				and kapal.has_method("lepaskan_pemain_untuk_respawn"):
			kapal.call("lepaskan_pemain_untuk_respawn")

## Respawn sentiasa dalam BaseState (SP & MP).
## Mati/respawn: tutup mod bina tile supaya butang Home dan mod bina tidak
## tersangkut selepas pemain bangkit semula (SP dan MP).
func _tutup_mod_bina() -> void:
	if not is_inside_tree():
		return
	for grid in get_tree().get_nodes_in_group("BuildGrid"):
		if is_instance_valid(grid) and grid.has_method("tutup_mod"):
			grid.call("tutup_mod")

func _tukar_ke_base_state() -> void:
	if not is_instance_valid(player):
		return
	var sm = player.get_node_or_null("StateMachine")
	if sm == null:
		return
	var state_base = sm.get_node_or_null("BaseState")
	if state_base == null:
		return
	if sm.get("state_sekarang") != state_base and sm.has_method("tukar_state"):
		sm.call("tukar_state", state_base)

## Animasi platform spawn yang sama untuk SP dan MP.
func _mainkan_kesan_platform() -> void:
	if not is_inside_tree():
		return
	var platform := get_tree().get_first_node_in_group("PlatformSpawn")
	if platform != null and platform.has_method("mainkan_kesan_spawn"):
		platform.call("mainkan_kesan_spawn")

## Titik respawn sentiasa ikut platform spawn yang wujud, bukan lokasi mati
## atau titik rawak.
func _posisi_respawn_platform() -> Vector2:
	if is_inside_tree():
		var platform := get_tree().get_first_node_in_group("PlatformSpawn")
		if platform is Node2D and is_instance_valid(platform):
			return (platform as Node2D).global_position
	return respawn_position

# FUNGSI YANG DIPANGGIL APABILA PEMAIN KLIK BUTANG "RESPAWN"
func _on_respawn_pressed() -> void:
	if _sedang_respawn:
		return
	# Hanya butang yang sudah tamat kira detik boleh mencetuskan respawn.
	if is_instance_valid(_respawn_button) and _respawn_button.disabled:
		return
	_is_respawning = true
	_sedang_respawn = true
	_kira_detik_aktif = false
	print("RESPAWN SYSTEM: Butang ditekan. Memulakan kelahiran semula di platform...")
	_tutup_mod_bina()
	
	# Lepas tekan, disable butang serta-merta dan tutup pop-up.
	if is_instance_valid(_respawn_button):
		_respawn_button.disabled = true

	# Semua punca kematian (Hunger, Thirsty, serangan, dalam kapal) guna logik
	# kongsi ini: keluar kapal dahulu supaya kapal tidak menarik pemain balik.
	keluarkan_pemain_dari_kapal()
	if not is_instance_valid(player):
		_is_respawning = false
		_sedang_respawn = false
		return

	# Tutup pop-up terus (tiada skrin gelap/fade).
	_buang_popup()

	# --- TELEPORT KE PLATFORM SPAWN & RESET DATA PLAYER ---
	player.visible = true
	player.modulate = Color.WHITE
	if player.has_method("reset_lapisan_kawasan"):
		player.call("reset_lapisan_kawasan")
	player.global_position = _posisi_respawn_platform()
	if player is CharacterBody2D:
		player.velocity = Vector2.ZERO
		player.set_collision_layer_value(1, true)
		# Pemain tak langgar pemain/bot lain (mask layer 1 mati).
		player.set_collision_mask_value(1, false)
	_tukar_ke_base_state()
	var status_respawn := player.get_node_or_null("StatusPemain")
	if status_respawn != null and status_respawn.has_method("reset_penuh"):
		status_respawn.call("reset_penuh")
	
	if is_instance_valid(_cached_health_component):
		if bool(_cached_health_component.get("rangkaian")) and not NetworkManager.mod_server:
			# Multiplayer: HP penuh datang dari server (vital_respawn).
			var penghantar := get_tree().get_first_node_in_group("MultiplayerWorld")
			if penghantar != null and penghantar.has_method("hantar_vital"):
				penghantar.call("hantar_vital", {"aksi": "respawn"})
			else:
				NetworkManager.send({"type": "vital_respawn"})
		else:
			_cached_health_component.set("hp", _cached_health_component.get("max_hp"))
			if _cached_health_component.has_method("selesaikan_state_mati"):
				_cached_health_component.call("selesaikan_state_mati")
			else:
				_cached_health_component.set("is_dead", false)
		
	if is_instance_valid(_cached_target_sprite):
		_cached_target_sprite.modulate = Color.WHITE
		_cached_target_sprite.modulate.a = 1.0
		
	if player is CharacterBody2D:
		player.velocity = Vector2.ZERO
		player.set_collision_layer_value(1, true)
		# Pemain tak langgar pemain/bot lain (mask layer 1 mati).
		player.set_collision_mask_value(1, false)
	player.set_physics_process(true)
	player.set_process(true)
	var sm := player.get_node_or_null("StateMachine")
	if sm != null:
		if sm.has_method("_kosongkan_semua_sentuhan"):
			sm.call("_kosongkan_semua_sentuhan")
		sm.set_process_input(true)
		sm.set_process_unhandled_input(true)
		sm.set_physics_process(true)

	# Pemain terus kelihatan dan boleh bergerak sebaik tekanan Respawn.
	_mainkan_kesan_platform()
	Sfx.mainkan("respawn", -9.0)

	# Kekalkan _is_respawning sehingga animasi platform tamat supaya kesan
	# respawn server tidak mencetuskan animasi/bunyi kedua.
	if is_inside_tree():
		var platform := get_tree().get_first_node_in_group("PlatformSpawn")
		var had_masa := Time.get_ticks_msec() + 3000
		while platform != null and is_instance_valid(platform) \
				and bool(platform.get("sedang_beranimasi")) and Time.get_ticks_msec() < had_masa:
			await get_tree().process_frame

	_is_respawning = false
	_sedang_respawn = false
	print("RESPAWN SYSTEM: Fasa kelahiran semula selesai sepenuhnya!")
