extends Node

@export_group("Respawn Configuration")
@export var respawn_position: Vector2 = PlatformSpawn.POSISI_SPAWN

@export_group("Respawn Visual Settings")
@export var fade_out_duration: float = 2.0  # Masa skrin bertukar gelap (2 saat)
@export var fade_in_duration: float = 2.0   # Masa skrin kembali cerah (2 saat)

@onready var player: CharacterBody2D = get_parent()

# Menyimpan rujukan komponen untuk diproses selepas butang ditekan
var _cached_health_component: Node = null
var _cached_target_sprite: Node2D = null
var _canvas_layer: CanvasLayer = null
var _black_screen: ColorRect = null
var _menu_container: VBoxContainer = null
var _respawn_button: Button = null  # Simpan rujukan butang ke global variable

# 🛡️ PENGANWAL KESELAMATAN: Menghalang fungsi utama dipanggil bertindih
var _is_respawning: bool = false

func execute_player_respawn(health_component: Node, target_sprite: Node2D) -> void:
	if not is_instance_valid(player): return
	
	# 🛑 SEKATAN 1: Jika proses respawn sedang berjalan, abaikan panggilan baru
	if _is_respawning: return
	_is_respawning = true
	_tutup_mod_bina()
	# Semua punca kematian (bunuh/hunger/thirsty): keluar kapal serta-merta
	# guna logik exit sedia ada supaya kapal tidak lagi dikawal semasa mati.
	keluarkan_pemain_dari_kapal()
	
	# Simpan rujukan ke dalam cache pembolehubah
	_cached_health_component = health_component
	_cached_target_sprite = target_sprite
	
	print("RESPAWN SYSTEM: Memulakan fasa peralihan skrin gelap (2 Saat)...")
	
	# 1. CIPTA LAPISAN GHAIB UNTUK ANTARAMUKA KEMATIAN
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.layer = 100
	
	# Skrin hitam penuh
	_black_screen = ColorRect.new()
	_black_screen.color = Color(0, 0, 0, 0)
	_black_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas_layer.add_child(_black_screen)
	
	# Bekas susunan menegak (VBoxContainer) diletaktan di tengah skrin
	_menu_container = VBoxContainer.new()
	_menu_container.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu_container.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu_container.modulate.a = 0.0 # Mula dengan ghaib
	_menu_container.theme_type_variation = "VBoxContainer"
	_menu_container.add_theme_constant_override("separation", 20) # Jarak antara teks dan butang
	_canvas_layer.add_child(_menu_container)
	
	# Cipta Teks "YOU HAVE DIED"
	var death_label = Label.new()
	death_label.text = "YOU HAVE DIED"
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.add_theme_font_size_override("font_size", 28)
	death_label.add_theme_color_override("font_color", Color(0.9, 0.1, 0.1, 1.0)) 
	_menu_container.add_child(death_label)
	
	# Cipta Butang "RESPAWN"
	_respawn_button = Button.new()
	_respawn_button.text = "  RESPAWN  "
	_respawn_button.custom_minimum_size = Vector2(200, 50)
	_respawn_button.add_theme_font_size_override("font_size", 20)
	
	# ⚡ PENTING: Kunci butang siap-siap semasa ia halimunan! Pemain tak boleh tekan.
	_respawn_button.disabled = true
	_respawn_button.focus_mode = Control.FOCUS_NONE  # Halang daripada auto-focus keyboard/controller
	
	_respawn_button.pressed.connect(_on_respawn_pressed)
	_menu_container.add_child(_respawn_button)
	
	# Masukkan keseluruhan UI ke dalam Scene Utama
	get_tree().current_scene.add_child(_canvas_layer)
	
	# 2. FASA SKRIN BERTUKAR GELAP PERLAHAN (FADE OUT - 2 SAAT)
	var fade_tween = create_tween()
	fade_tween.tween_property(_black_screen, "color:a", 1.0, fade_out_duration)
	await fade_tween.finished
	
	# 3. PAPARKAN MENU TEKS DAN BUTANG SECARA PUDAR LEMBUT
	var menu_tween = create_tween()
	menu_tween.tween_property(_menu_container, "modulate:a", 1.0, 0.4)
	await menu_tween.finished  # Tunggu menu muncul sepenuhnya dahulu
	
	# 🔓 BUKA KUNCI BUTANG: Dah habis gelap dan menu dah keluar, barulah boleh ditekan!
	if is_instance_valid(_respawn_button):
		_respawn_button.disabled = false
		_respawn_button.focus_mode = Control.FOCUS_ALL
		print("RESPAWN SYSTEM: Menu sedia. Butang diaktifkan untuk klik.")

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

# FUNGSI YANG DIPANGGIL APABILA PEMAIN KLIK BUTANG "RESPAWN"
func _on_respawn_pressed() -> void:
	print("RESPAWN SYSTEM: Butang ditekan. Memulakan fasa teleportasi...")
	_is_respawning = true
	_tutup_mod_bina()
	
	# ⚡ SEKATAN KEDUA: Lepas tekan je, terus disable semula serta-merta!
	if is_instance_valid(_respawn_button):
		_respawn_button.disabled = true

	# Semua punca kematian (Hunger, Thirsty, serangan) guna logik kongsi ini:
	# keluar kapal dahulu supaya kapal tidak menarik pemain balik.
	keluarkan_pemain_dari_kapal()

	# Sembunyikan player sepanjang skrin gelap. Player hanya ditunjuk pada
	# frame yang sama dengan fade mula cerah, animasi platform dan bunyi.
	if is_instance_valid(player):
		player.visible = false
	if is_instance_valid(_cached_target_sprite):
		_cached_target_sprite.modulate.a = 0.0

	# --- FASA GHAIB: TELEPORT KE PLATFORM SPAWN & RESET DATA PLAYER ---
	player.global_position = respawn_position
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
			_cached_health_component.hp = _cached_health_component.max_hp
			if _cached_health_component.has_method("selesaikan_state_mati"):
				_cached_health_component.call("selesaikan_state_mati")
			else:
				_cached_health_component.is_dead = false
		
	if is_instance_valid(_cached_target_sprite):
		_cached_target_sprite.modulate = Color.WHITE
		_cached_target_sprite.modulate.a = 0.0
		
	if player is CharacterBody2D:
		player.velocity = Vector2.ZERO
		player.set_collision_layer_value(1, true)
		player.set_collision_mask_value(1, true)
		
	# Tunggu sekejap dalam gelap supaya teleport dan reset selesai sebelum
	# pemain dipapar. Selepas ini player tetap dalam gelap; tween lain yang
	# turunkan alpha juga menurunkan modulate player bercampur dengan gelap.
	await get_tree().create_timer(0.1).timeout

	# Padam bekas menu (teks & butang) selepas fasa teleportasi selesai
	if is_instance_valid(_menu_container):
		_menu_container.queue_free()

	# 4. FADE CERAH + PLAYER + ANIMASI + BUNYI SERENTAK (frame sama).
	# Player muncul, animasi platform mula dan bunyi respawn main serentak
	# dengan fade mula cerah. Fade penuh hilang hanya selepas animasi habis.
	if is_instance_valid(player):
		player.visible = true
		player.modulate.a = 1.0
		if player is CharacterBody2D:
			player.velocity = Vector2.ZERO
		# Pemain terus boleh bergerak sebaik karakter muncul (tanpa tunggu
		# fade/animasi platform habis).
		player.set_physics_process(true)
		player.set_process(true)
		var sm = player.get_node_or_null("StateMachine")
		if sm != null:
			if sm.has_method("_kosongkan_semua_sentuhan"):
				sm.call("_kosongkan_semua_sentuhan")
			sm.set_process_input(true)
			sm.set_process_unhandled_input(true)
			sm.set_physics_process(true)
	if is_instance_valid(_cached_target_sprite):
		_cached_target_sprite.modulate = Color.WHITE
		_cached_target_sprite.modulate.a = 1.0
	_mainkan_kesan_platform()
	Sfx.mainkan("respawn", -9.0)

	var tempoh_cerah: float = maxf(fade_in_duration, 0.05)
	var mula_fade := Time.get_ticks_msec()
	if is_instance_valid(_black_screen):
		var bright_tween = create_tween()
		bright_tween.tween_property(_black_screen, "color:a", 0.35, minf(tempoh_cerah * 0.35, 0.35))
		await bright_tween.finished
		var platform := get_tree().get_first_node_in_group("PlatformSpawn")
		var had_masa := Time.get_ticks_msec() + 3000
		while platform != null and is_instance_valid(platform) \
				and bool(platform.get("sedang_beranimasi")) and Time.get_ticks_msec() < had_masa:
			await get_tree().process_frame
		var baki: float = maxf(tempoh_cerah - float(Time.get_ticks_msec() - mula_fade) / 1000.0, 0.05)
		var bright_tween2 = create_tween()
		bright_tween2.tween_property(_black_screen, "color:a", 0.0, baki)
		await bright_tween2.finished

	# 5. BERSIHKAN LAPISAN UI DARI MEMORI
	if is_instance_valid(_canvas_layer):
		_canvas_layer.queue_free()
		
	# Buka semula pintu sekatan keselamatan utama
	_is_respawning = false
	print("RESPAWN SYSTEM: Fasa kelahiran semula selesai sepenuhnya!")
