extends Node2D

const SafeArea := preload("res://scene/ui/SafeArea.gd")
const NPC_PESA := preload("res://npc/NpcPesa.gd")
const BotPathOverlayScript := preload("res://scene/level_3/BotPathOverlay.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")
const PintasanPapanKekunciRef := preload("res://scene/ui/PintasanPapanKekunci.gd")
const IkonInteraksiRef := preload("res://scene/ui/IkonInteraksi.gd")

var player_scene = preload("res://scene/astro/astro2.tscn")
var local_player: CharacterBody2D
@onready var ysort = $Y_Sort_Container

const IKON_MENU: Texture2D = preload("res://scene/ui/menu_icon.png")
const IKON_PETA: Texture2D = preload("res://scene/ui/map_icon.svg")

# Node overlay untuk mengawal skrin gelap/terang milik level_3
var overlay_gelap: ColorRect

# Panel SAVE/LOAD yang sedang dibuka (null kalau tiada).
var _menu_simpan: SaveMenu = null

# Pengurus ikon tembak untuk mob NEUTRAL.
var ikon_tembak: IkonTembak = null

# Nod tutorial pemain baharu (senarai semak + coach mark).
var tutorial: Tutorial = null

# Kamera khas untuk paparan peta penuh skrin.
var kamera_peta: Camera2D
# Overlay radar (CanvasLayer) atas dunia; permainan tidak dipause.
var peta: MapOverlay

func _ready() -> void:
	# Server headless pemilik dunia: hanya simulasi objek dunia, tiada UI,
	# save atau pemain tempatan.
	if NetworkManager.mod_server:
		return
	# 1. Bina lapisan hitam pekat bersiap sedia di bawah lapisan menu (Alpha = 1.0)
	bina_overlay_mula()
	_bina_hud_hp_pemain()
	_terapkan_safe_area_atas()
	_bina_peta()
	_bina_bot_path_overlay()
	_bina_baris_bawah()
	_bina_pintasan_papan_kekunci()
	if not NetworkManager.aktif:
		_bina_tutorial()
	_bina_ikon_tembak()
	_bina_ikon_interaksi()
	
	# Semua butang HUD kiri (Build, Inventory, Home, Drone, Threat, dll.)
	# berbunyi klik. Butang dinamik memasang semula selepas ia dibina.
	var hud_kiri := get_node_or_null("CanvasLayer/MarginContainer/VBoxContainer")
	if hud_kiri != null:
		Sfx.pasang_klik(hud_kiri)
	# Butang HUD kanan pemain (interaksi, inventori, 5 slot peralatan).
	var hud_kanan_pemain := get_node_or_null("IkonInteraksi/ButangSisiPemain")
	if hud_kanan_pemain != null:
		Sfx.pasang_klik(hud_kanan_pemain)

	# 2. Hubungkan isyarat daripada JSON
	if not SaveManager.semua_data_siap_di_load.is_connected(proses_selesai_load_json):
		SaveManager.semua_data_siap_di_load.connect(proses_selesai_load_json)
	
	# 3. Mod multiplayer tidak guna save single player: terus mula dunia.
	if NetworkManager.aktif:
		proses_selesai_load_json()
		return
	# 3. Panggil fungsi load JSON untuk mula menyusun perabot
	SaveManager.load_game()

## Satu pengurus ikon tembak dalam level. Ikon hanya muncul untuk mob NEUTRAL
## yang berada dalam jarak tembakan.
func _bina_bot_path_overlay() -> void:
	if has_node("BotPathOverlay"):
		return
	var nod := BotPathOverlayScript.new()
	nod.name = "BotPathOverlay"
	add_child(nod)

func _bina_pintasan_papan_kekunci() -> void:
	if has_node("PintasanPapanKekunci"):
		return
	var nod := Node.new()
	nod.name = "PintasanPapanKekunci"
	nod.set_script(PintasanPapanKekunciRef)
	add_child(nod)

func _bina_ikon_tembak() -> void:
	if is_instance_valid(ikon_tembak):
		return
	ikon_tembak = IkonTembak.new()
	ikon_tembak.name = "IkonTembak"
	ikon_tembak.add_to_group("HudKanan")
	add_child(ikon_tembak)

## Ikon interaksi perabot di sebelah kanan skrin (SP dan MP).
func _bina_ikon_interaksi() -> void:
	if has_node("IkonInteraksi"):
		return
	var nod = IkonInteraksiRef.new()
	nod.name = "IkonInteraksi"
	add_child(nod)


func _bina_hud_hp_pemain() -> void:
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	# Elak duplikasi jika fungsi dipanggil semula
	if canvas.has_node("PlayerHpHud"):
		return
	var hud := Control.new()
	hud.name = "PlayerHpHud"
	hud.add_to_group("HudKanan")
	hud.set_script(load("res://scene/ui/PlayerHpHud.gd"))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Letak full rect; kedudukan sebenar bar diurus dalam PlayerHpHud (atas kanan)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.offset_left = 0
	hud.offset_right = 0
	hud.offset_top = 0
	hud.offset_bottom = 0
	canvas.add_child(hud)

# HUD jalur atas (label FPS/CPU/Mem/Ping dan butang bina) turun ke bawah
# status bar/notch. Tiada perubahan apabila inset 0 (desktop/web/Android).
func _terapkan_safe_area_atas() -> void:
	var inset: float = SafeArea.inset_atas()
	if inset <= 0.0:
		return
	var fps_label := get_node_or_null("CanvasLayer/FPSLabel") as Control
	if fps_label != null:
		SafeArea.alih_atas(fps_label, fps_label.offset_top, fps_label.offset_bottom, inset)
	var bina := get_node_or_null("CanvasLayer/MarginContainer") as Control
	if bina != null:
		SafeArea.alih_atas(bina, bina.offset_top, bina.offset_bottom, inset)


# Membina lapisan hitam pekat di awal game
func bina_overlay_mula() -> void:
	overlay_gelap = ColorRect.new()
	overlay_gelap.color = Color(0, 0, 0, 1.0) # Sedia ada hitam pekat
	overlay_gelap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE supaya input sentuh/klik terus sampai ke pemain semasa fade visual
	overlay_gelap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var canvas_layer = CanvasLayer.new()
	canvas_layer.layer = 99 # Diletakkan di layer 99 (Menu tadi berada di layer 100)
	canvas_layer.add_child(overlay_gelap)
	add_child(canvas_layer)

# DIPANGGIL SELEPAS ISYARAT JSON DITERIMA
func proses_selesai_load_json() -> void:
	# 1. Lahirkan player selepas semua perabot siap disusun
	spawn_local()
	# NPC Pesa dimatikan dalam singleplayer buat masa ini (MP kekal dihos server).
	
	# 2. 🌟 MENURUT LOGIK BARU: Tunggu masa bertenang 0.3 saat sejurus selepas isyarat JSON selesai
	print("[World] Isyarat JSON diterima. Menahan skrin hitam selama 0.3 saat...")
	await get_tree().create_timer(0.3).timeout
	
	# 3. Padam perisai hitam autoload yang menutup skrin semasa pertukaran scene.
	#        Overlay hitam milik level_3 di bawahnya menyambung paparan tanpa kelip.
	SceneTransition.buang_perisai()
	
	# 4. Mulakan kesan fade terang milik level_3 sendiri selama 1 saat
	mulakan_fade_terang()

## NPC PesaTheBot dalam dunia single player (MP: dihos server, dipapar sebagai pemain jauh).
func _spawn_npc_pesa() -> void:
	if has_node("NpcPesa"):
		return
	var host: Node = NPC_PESA.new()
	host.name = "NpcPesa"
	add_child(host)

func spawn_local() -> void:
	if is_instance_valid(local_player):
		return
		
	var existing_player = get_tree().get_first_node_in_group("Player")
	if is_instance_valid(existing_player):
		local_player = existing_player
		print("[World] Player dikesan sudah wujud. Batal spawn.")
		return
		
	local_player = player_scene.instantiate()
	local_player.set_meta("local", true)
	# Visual cut-out aktif secara lalai (lelaki jika tiada pilihan jantina).
	EquipAuroraRef.pastikan_visual(local_player)
	if NetworkManager.aktif:
		# Mod multiplayer: kedudukan mula tetap, bukan dari save single player.
		local_player.global_position = PlatformSpawn.POSISI_SPAWN
	else:
		# Guna kedudukan simpanan; kalau tiada, titik mula asal (atas platform).
		local_player.global_position = SaveManager.posisi_awal_player(PlatformSpawn.POSISI_SPAWN)
		# Tetapkan state simpanan SEBELUM masuk tree supaya StateMachine tidak
		# kembali ke BaseState selepas _ready.
		var nama_state := SaveManager.nama_state_player()
		if nama_state != "":
			var sm = local_player.get_node_or_null("StateMachine")
			if sm != null:
				var state_simpan = sm.get_node_or_null(NodePath(nama_state))
				if state_simpan != null:
					sm.set("state_awal", state_simpan)
	
	ysort.add_child(local_player)
	if NetworkManager.aktif:
		_bina_dunia_multiplayer()
	else:
		# Pulihkan HP dan tenaga pemain yang disimpan.
		SaveManager.pakai_data_player(local_player)
		# Animasi spawn hanya untuk New Game; Load Game terus tanpa animasi.
		if SaveManager.slot_aktif == "":
			_mainkan_kesan_platform_spawn()
	print("[World] Local spawned ✔")

## Animasi spawn/respawn platform (logik sama untuk SP dan MP).
func _mainkan_kesan_platform_spawn() -> void:
	var platform := get_node_or_null("PlatformSpawn")
	if platform != null and platform.has_method("mainkan_kesan_spawn"):
		platform.call("mainkan_kesan_spawn")

func _bina_dunia_multiplayer() -> void:
	if has_node("MultiplayerWorld"):
		return
	var dunia := Node.new()
	dunia.name = "MultiplayerWorld"
	dunia.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	add_child(dunia)

# Memudar skrin hitam kepada terang semula (Fade Out skrin hitam)
func mulakan_fade_terang() -> void:
	print("[World] Memulakan fade out skrin hitam selama 1 saat...")
	var tween = create_tween()
	
	# Tukar alpha daripada 1.0 ke 0.0 selama 1 saat, bersambung lancar ke dalam game
	tween.tween_property(overlay_gelap, "color:a", 0.0, 1.0)
	await tween.finished
	
	# Padam node parent CanvasLayer overlay setelah selesai untuk jimat RAM
	if is_instance_valid(overlay_gelap):
		overlay_gelap.get_parent().queue_free()

# ==========================================
# FUNGSI SAVE DUNIA
# ==========================================
func save_world() -> void:
	SaveManager.save_game()
	print("[World] Dunia hibrid berjaya disimpan ke storan!")

# Satu baris bawah kanan: [CHEAT] [PETA] [MENU] dalam HBoxContainer yang
# dikunci dekat bottom. Menu paling kanan, peta di kirinya, cheat di kiri lagi.
# Dalam MP, CheatMode membuang sendiri dan HBox tinggal [PETA] [MENU].
func _bina_baris_bawah() -> void:
	var canvas = get_node_or_null("CanvasLayer")
	if canvas == null or canvas.has_node("BarisBawahKanan"):
		return
	var baris := HBoxContainer.new()
	baris.name = "BarisBawahKanan"
	baris.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	baris.offset_left = -150
	baris.offset_top = -62
	baris.offset_right = -10
	baris.offset_bottom = -10
	baris.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	baris.grow_vertical = Control.GROW_DIRECTION_BEGIN
	baris.alignment = BoxContainer.ALIGNMENT_END
	baris.add_theme_constant_override("separation", 4)
	baris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(baris)
	var cheat = canvas.get_node_or_null("CheatMode")
	if cheat != null and is_instance_valid(cheat) and not cheat.is_queued_for_deletion():
		canvas.remove_child(cheat)
		baris.add_child(cheat)
	_bina_butang_peta()
	_bina_butang_menu()


# Butang MENU di hujung kanan baris bawah. Panel menu mengandungi SAVE, LOAD
# dan NEW GAME.
func _bina_butang_menu() -> void:
	var baris := get_node_or_null("CanvasLayer/BarisBawahKanan") as HBoxContainer
	if baris == null or baris.has_node("ButangMenu"):
		return

	var butang := Button.new()
	butang.name = "ButangMenu"
	butang.icon = IKON_MENU
	butang.expand_icon = true
	butang.flat = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(40, 40)
	butang.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	butang.pressed.connect(_buka_menu_game)
	baris.add_child(butang)


# Butang kecil peta: buka/tutup panel radar dalam HUD. Duduk di kiri MENU
# dalam HBox baris bawah yang sama.
func _bina_butang_peta() -> void:
	var baris := get_node_or_null("CanvasLayer/BarisBawahKanan") as HBoxContainer
	if baris == null or baris.has_node("ButangPeta"):
		return

	var butang := Button.new()
	butang.name = "ButangPeta"
	butang.icon = IKON_PETA
	butang.expand_icon = true
	butang.flat = true
	butang.focus_mode = Control.FOCUS_NONE
	butang.custom_minimum_size = Vector2(40, 40)
	butang.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	butang.pressed.connect(_togol_peta)
	baris.add_child(butang)


# Sediakan kamera peta (keserasian) dan overlay radar sekali sahaja.
func _bina_peta() -> void:
	if is_instance_valid(peta):
		return

	kamera_peta = Camera2D.new()
	kamera_peta.name = "KameraPeta"
	kamera_peta.enabled = false
	kamera_peta.position_smoothing_enabled = false
	# Kekal dikemas kini walaupun SceneTree dipause semasa peta dibuka.
	kamera_peta.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(kamera_peta)

	peta = MapOverlay.new()
	add_child(peta)


# Buka/tutup panel radar HUD. Permainan tidak dipause.
func _togol_peta() -> void:
	if LapisanPanelUI.ui_dikunci(self):
		if is_instance_valid(peta) and peta.terbuka():
			peta.tutup()
		return
	if not is_instance_valid(peta) or not is_instance_valid(kamera_peta):
		return
	if peta.terbuka():
		peta.tutup()
		return
	var pemain: Node2D = null
	if is_instance_valid(local_player) and local_player is Node2D:
		pemain = local_player as Node2D
	else:
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			pemain = p as Node2D
	if pemain == null:
		return
	var kamera_pemain := pemain.get_node_or_null("Camera2D") as Camera2D
	if kamera_pemain == null:
		return
	var hud := get_node_or_null("CanvasLayer") as CanvasLayer
	# Hantar pemain lokal supaya MP hanya merekod kawasan player sendiri.
	peta.buka(kamera_peta, kamera_pemain, hud, pemain.global_position, pemain)

# ==========================================
# TUTORIAL PEMAIN BAHARU
# ==========================================
# Tutorial memadam dirinya sendiri kalau pemain sudah lepas tutorial
# (status disimpan dalam user://tutorial.json).
func _bina_tutorial() -> void:
	if is_instance_valid(tutorial):
		return
	tutorial = Tutorial.new()
	tutorial.tamat.connect(_tutorial_tamat)
	add_child(tutorial)


# Butang "Reset Tutorial" dalam menu: status sudah dipadam oleh SaveMenu,
# jadi bina semula tutorial serta-merta dari langkah pertama.
func mula_tutorial_semula() -> void:
	if is_instance_valid(tutorial):
		tutorial.queue_free()
		tutorial = null
	_bina_tutorial()


func _tutorial_tamat() -> void:
	tutorial = null


# ==========================================
# MENU SAVE / LOAD / NEW GAME DALAM GAME (game pause)
# ==========================================
func _buka_menu_game() -> void:
	_buka_menu(SaveMenu.MOD_MENU)

func _buka_menu(mod: int) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if is_instance_valid(_menu_simpan):
		return
	# Dalam multiplayer, dunia terus berjalan; jangan bekukan SceneTree.
	if not NetworkManager.aktif:
		get_tree().paused = true
	_menu_simpan = SaveMenu.new()
	_menu_simpan.mod_semasa = mod
	_menu_simpan.ditutup.connect(_tutup_menu)
	add_child(_menu_simpan)

func _tutup_menu() -> void:
	get_tree().paused = false
	if is_instance_valid(_menu_simpan):
		_menu_simpan.queue_free()
		_menu_simpan = null

func _physics_process(_delta: float) -> void:
	pass 

func _on_init(_data):
	pass

func _on_world_update(_players: Dictionary):
	pass
