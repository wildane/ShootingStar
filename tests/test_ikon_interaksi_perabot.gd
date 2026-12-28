extends Node2D

## Ujian headless ikon interaksi perabot di sebelah kanan skrin:
## - Ikon muncul untuk perabot dalam jarak interaksi (player_dekat) dan hilang
##   bila jauh / UI terbuka / pemain dalam kapal.
## - Saiz dan tepi kanan ikon sama dengan ikon Board kapal; blok HUD kanan
##   berpusat menegak pada sisi kanan skrin.
## - Bila beberapa perabot dekat, yang paling dekat dipilih.
## - Tekan ikon membuka UI perabot yang betul (termasuk perabot neutral).
## - Ikon kapal dan beg masih berfungsi; perabot terdekat memenangi slot sama.
## - SP guna pemain tunggal; MP (-- --mod=mp dalam ujian) guna pemain tempatan
##   (meta local) dan mengabaikan pemain jauh.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const IkonWarnaRef := preload("res://scene/ui/IkonWarna.gd")
const STORAGE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const SMELTER := preload("res://scene/level_3/build_system/smelter/Smelter_Actual.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const KITCHEN := preload("res://scene/level_3/build_system/kitchen_table/KitchenTable_Actual.tscn")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const BEG := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const NEUTRAL_SMELTER := preload("res://scene/level_3/build_system/neutral/smelter_neutral.gd")
const NEUTRAL_FABRICATOR := preload("res://scene/level_3/build_system/neutral/fabricator_neutral.gd")
const NEUTRAL_KITCHEN := preload("res://scene/level_3/build_system/neutral/kitchen_neutral.gd")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

var lulus: bool = true
var mp_mode: bool = false
var _dunia: Node2D = null
var _pemain: CharacterBody2D = null
var _ikon: CanvasLayer = null
var _butang: Button = null
var _kapal: Node2D = null
var _kapal_btn: Button = null
var _storan: Node2D = null
var _smelter: Node2D = null
var _fab: Node2D = null
var _kitchen: Node2D = null
var _nsmelter: Node2D = null
var _nfab: Node2D = null
var _nkitchen: Node2D = null
var _ikon_storan: Texture2D = null
var _ikon_smelter: Texture2D = null
var _ikon_fab: Texture2D = null
var _ikon_kitchen: Texture2D = null
var _rect_kapal: Rect2 = Rect2()

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _buat_pemain(pos: Vector2, nama: String, tempatan: bool) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = nama
	p.add_to_group("Player")
	p.set_meta("local", tempatan)
	if not tempatan:
		p.set_meta("id_jauh", 1)
	_dunia.add_child(p)
	p.global_position = pos
	return p

func _matikan_dekat() -> void:
	for n in [_storan, _smelter, _fab, _kitchen, _nsmelter, _nfab, _nkitchen]:
		if n != null and is_instance_valid(n):
			n.set("player_dekat", false)

func _tutup_menu(nod: Node) -> void:
	if nod.has_method("_on_butang_tutup_pressed"):
		nod.call("_on_butang_tutup_pressed")
	var m = nod.get("menu_ui")
	if m is CanvasItem:
		(m as CanvasItem).visible = false

func _item() -> Dictionary:
	return {"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 1}

func _jalan() -> void:
	_dunia = Node2D.new()
	_dunia.name = "DuniaUji"
	add_child(_dunia)
	_pemain = _buat_pemain(Vector2.ZERO, "PemainTempatan", true)
	await get_tree().process_frame

	_ikon = IKON.new()
	_ikon.name = "IkonInteraksi"
	add_child(_ikon)
	await get_tree().process_frame
	_butang = _ikon.get("_butang")
	_semak(_butang != null and _butang is Button, "I0: butang ikon interaksi perabot wujud")

	_kapal = SHIP.instantiate()
	_dunia.add_child(_kapal)
	_kapal.global_position = Vector2(1000.0, 0.0)
	await get_tree().process_frame
	_kapal.set_physics_process(false)
	_kapal.set_process(false)
	_kapal_btn = _kapal.get("_butang_board")
	_semak(_kapal_btn != null, "I1: butang Board kapal wujud")

	_storan = STORAGE.instantiate()
	_dunia.add_child(_storan)
	_storan.global_position = Vector2(-300.0, 0.0)
	_smelter = SMELTER.instantiate()
	_dunia.add_child(_smelter)
	_smelter.global_position = Vector2(-350.0, 0.0)
	_fab = FABRICATOR.instantiate()
	_dunia.add_child(_fab)
	_fab.global_position = Vector2(-400.0, 0.0)
	_kitchen = KITCHEN.instantiate()
	_dunia.add_child(_kitchen)
	_kitchen.global_position = Vector2(-450.0, 0.0)

	_nsmelter = SMELTER.instantiate()
	_nsmelter.set_script(NEUTRAL_SMELTER)
	_dunia.add_child(_nsmelter)
	_nsmelter.global_position = Vector2(-500.0, 0.0)
	_nfab = FABRICATOR.instantiate()
	_nfab.set_script(NEUTRAL_FABRICATOR)
	_dunia.add_child(_nfab)
	_nfab.global_position = Vector2(-550.0, 0.0)
	_nkitchen = KITCHEN.instantiate()
	_nkitchen.set_script(NEUTRAL_KITCHEN)
	_dunia.add_child(_nkitchen)
	_nkitchen.global_position = Vector2(-600.0, 0.0)
	await _tunggu(150)

	await _uji_sp()
	await _uji_mp()
	await _uji_level()

	NetworkManager.aktif = false
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", "true" if lulus else "false"])
	get_tree().quit(0 if lulus else 1)

# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	# Kapal sahaja dekat: ikon Board masih muncul, ikon perabot tidak.
	_kapal.global_position = Vector2(0.0, -20.0)
	_kapal.call("_segarkan_butang")
	await _tunggu(60)
	_semak(_butang.visible and _butang.tooltip_text == "Board" and not _kapal_btn.visible,
		"SP1: dekat kapal sahaja -> slot atas HUD jadi Board, ikon perabot tersembunyi")
	_rect_kapal = _kapal_btn.get_global_rect()
	_kapal.global_position = Vector2(1000.0, 0.0)
	_kapal.call("_segarkan_butang")

	# Perabot dekat: ikon muncul di kedudukan dan saiz sama dengan ikon kapal.
	_storan.global_position = Vector2(0.0, 20.0)
	_storan.set("player_dekat", true)
	IkonWarnaRef.jumlah_jana = 0
	await _tunggu(80)
	_semak(_butang.visible and _butang.icon != null,
		"SP2: dekat Storage -> ikon interaksi perabot muncul dengan ikon")
	_semak(int(IkonWarnaRef.jumlah_jana) == 0,
		"SP2b: ikon Storage guna PNG siap tanpa jana runtime (jana=%d)" % int(IkonWarnaRef.jumlah_jana))
	_semak(absf(_butang.get_global_rect().position.x - _rect_kapal.position.x) <= 0.5
		and _butang.get_global_rect().size.distance_to(_rect_kapal.size) <= 0.5,
		"SP3: saiz dan tepi kanan ikon perabot sama dengan ikon Board kapal (%s vs %s)"
		% [str(_butang.get_global_rect()), str(_rect_kapal)])
	var kolum_kanan: Control = _ikon.get("_kolum") as Control
	var tinggi_skrin: float = get_viewport().get_visible_rect().size.y
	_semak(kolum_kanan != null
			and absf(kolum_kanan.get_global_rect().get_center().y - tinggi_skrin * 0.5) <= 0.6,
		"SP3b: blok HUD kanan berpusat menegak pada sisi kanan skrin")
	_semak(IKON.jenis_ikon(_storan) == "storage" and _butang.tooltip_text == "Storage",
		"SP4: ikon ikut jenis Storage (%s)" % _butang.tooltip_text)
	_ikon_storan = _butang.icon

	# Jauh: ikon hilang.
	_storan.set("player_dekat", false)
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Character",
		"SP5: perabot jauh (player_dekat false) -> slot atas kembali Character")

	# Dua perabot dekat: yang paling dekat dipilih; tekan buka UI yang betul.
	_smelter.global_position = Vector2(0.0, 10.0)
	_smelter.set("player_dekat", true)
	_storan.global_position = Vector2(0.0, 30.0)
	_storan.set("player_dekat", true)
	IkonWarnaRef.jumlah_jana = 0
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Smelter",
		"SP6: Smelter lebih dekat daripada Storage -> ikon Smelter dipilih (%s)" % _butang.tooltip_text)
	_ikon_smelter = _butang.icon
	_semak(_ikon_smelter != null and _ikon_smelter != _ikon_storan,
		"SP7: ikon Smelter berbeza daripada ikon Storage")
	_semak(int(IkonWarnaRef.jumlah_jana) == 0,
		"SP7b: ikon Smelter guna PNG siap tanpa jana runtime (jana=%d)" % int(IkonWarnaRef.jumlah_jana))
	_butang.pressed.emit()
	_semak(_smelter.get("menu_ui").visible and not _storan.get("menu_ui").visible,
		"SP8: tekan ikon membuka UI Smelter, bukan Storage")
	await _tunggu(40)
	_semak(not _butang.visible, "SP9: UI perabot terbuka -> ikon disembunyikan")
	var kolum_hud: Control = _ikon.get("_kolum") as Control
	var lapis_smelter: CanvasLayer = _smelter.get_node("CanvasLayer") as CanvasLayer
	_semak(kolum_hud != null and not kolum_hud.visible
			and _ikon.layer < lapis_smelter.layer,
		"SP9b: UI perabot terbuka -> seluruh HUD kanan tersembunyi dan berada di bawah lapisan panel")
	_tutup_menu(_smelter)
	await _tunggu(80)
	_semak(_butang.visible, "SP10: UI ditutup -> ikon muncul semula")
	_semak(kolum_hud != null and kolum_hud.visible
			and kolum_hud.modulate.a > 0.99,
		"SP10b: UI perabot ditutup -> seluruh HUD kanan kembali kelihatan")

	# Tukar jarak: Storage lebih dekat -> ikon bertukar dan buka UI Storage.
	_storan.global_position = Vector2(0.0, 10.0)
	_smelter.global_position = Vector2(0.0, 30.0)
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Storage",
		"SP11: Storage lebih dekat -> ikon bertukar ke Storage (%s)" % _butang.tooltip_text)
	_butang.pressed.emit()
	_semak(_storan.get("menu_ui").visible and not _smelter.get("menu_ui").visible,
		"SP12: tekan ikon membuka UI Storage")
	_tutup_menu(_storan)
	await _tunggu(60)
	_matikan_dekat()
	await _tunggu(60)
	_semak(_butang.visible and _butang.tooltip_text == "Character",
		"SP13: semua perabot jauh -> slot atas kembali Character")

	# Dalam kapal: ikon perabot tidak muncul.
	_storan.global_position = Vector2(0.0, 10.0)
	_storan.set("player_dekat", true)
	_pemain.add_to_group("DalamKapal")
	await _tunggu(80)
	_semak(_butang.tooltip_text != "Storage",
		"SP14: pemain dalam kapal -> ikon perabot tidak dipaparkan")
	_pemain.remove_from_group("DalamKapal")
	await _tunggu(80)
	_semak(_butang.visible, "SP15: keluar kapal dalam jarak perabot -> ikon muncul")
	_matikan_dekat()

	# Perabot neutral: ikon dan UI sama seperti perabot pemain.
	_nsmelter.global_position = Vector2(0.0, 10.0)
	_nsmelter.set("player_dekat", true)
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Smelter" and _butang.icon == _ikon_smelter,
		"SP16: Smelter neutral -> ikon Smelter yang sama")
	_butang.pressed.emit()
	_semak(_nsmelter.get("menu_ui").visible, "SP17: tekan ikon membuka UI Smelter neutral")
	_tutup_menu(_nsmelter)
	_nsmelter.set("player_dekat", false)
	await _tunggu(60)

	_nfab.global_position = Vector2(0.0, 10.0)
	_nfab.set("player_dekat", true)
	IkonWarnaRef.jumlah_jana = 0
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Fabricator",
		"SP18: Fabricator neutral -> ikon Fabricator (%s)" % _butang.tooltip_text)
	_ikon_fab = _butang.icon
	_semak(_ikon_fab != null and _ikon_fab != _ikon_smelter,
		"SP19: ikon Fabricator berbeza daripada ikon Smelter")
	_semak(int(IkonWarnaRef.jumlah_jana) == 0,
		"SP19b: ikon Fabricator guna PNG siap tanpa jana runtime (jana=%d)" % int(IkonWarnaRef.jumlah_jana))
	_butang.pressed.emit()
	_semak(_nfab.get("menu_ui").visible, "SP20: tekan ikon membuka UI Fabricator neutral")
	_tutup_menu(_nfab)
	_nfab.set("player_dekat", false)
	await _tunggu(60)

	_nkitchen.global_position = Vector2(0.0, 10.0)
	_nkitchen.set("player_dekat", true)
	IkonWarnaRef.jumlah_jana = 0
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Kitchen",
		"SP21: Kitchen neutral -> ikon Kitchen (%s)" % _butang.tooltip_text)
	_ikon_kitchen = _butang.icon
	_semak(_ikon_kitchen != null and _ikon_kitchen != _ikon_smelter and _ikon_kitchen != _ikon_fab,
		"SP22: ikon Kitchen berbeza daripada Smelter/Fabricator")
	_semak(int(IkonWarnaRef.jumlah_jana) == 0,
		"SP22b: ikon Kitchen guna PNG siap tanpa jana runtime (jana=%d)" % int(IkonWarnaRef.jumlah_jana))
	_butang.pressed.emit()
	_semak(_nkitchen.get("menu_ui").visible, "SP23: tekan ikon membuka UI Kitchen neutral")
	await _tunggu(40)
	var lapis_kitchen: CanvasLayer = _nkitchen.get_node("CanvasLayer") as CanvasLayer
	_semak(kolum_hud != null and not kolum_hud.visible
			and lapis_kitchen.layer == LapisanPanelUI.LAPIS_PANEL
			and _ikon.layer < lapis_kitchen.layer,
		"SP23b: Kitchen terbuka -> HUD kanan di bawah panel dan semua ikon tersembunyi")
	_tutup_menu(_nkitchen)
	await _tunggu(80)
	_semak(kolum_hud != null and kolum_hud.visible,
		"SP23c: Kitchen ditutup -> seluruh HUD kanan kembali kelihatan")
	_nkitchen.set("player_dekat", false)
	await _tunggu(60)

	# Regresi ikon kapal: kapal dekat masih muncul; perabot lebih dekat menang.
	_kapal.global_position = Vector2(0.0, 20.0)
	_storan.global_position = Vector2(0.0, 40.0)
	_storan.set("player_dekat", true)
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(_butang.tooltip_text == "Board" and not _kapal_btn.visible,
		"SP24: kapal lebih dekat -> slot atas HUD jadi Board, ikon perabot tersembunyi")
	_kapal.global_position = Vector2(0.0, 40.0)
	_storan.global_position = Vector2(0.0, 10.0)
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(not _kapal_btn.visible and _butang.visible,
		"SP25: perabot lebih dekat -> ikon perabot menang, ikon Board tersembunyi")
	_kapal.global_position = Vector2(1000.0, 0.0)
	_storan.set("player_dekat", false)
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(not _kapal_btn.visible and _butang.visible and _butang.tooltip_text == "Character",
		"SP26: kapal dan perabot jauh -> slot atas Character, tiada ikon sasaran")

	# Regresi ikon beg: beg dekat masih muncul; perabot lebih dekat menang.
	var beg: Node2D = BEG.spawn(_dunia, Vector2(0.0, 10.0), [_item()])
	await _tunggu(60)
	_storan.global_position = Vector2(0.0, 25.0)
	_storan.set("player_dekat", true)
	await _tunggu(80)
	beg.call("_kemas_kini_butang")
	await _tunggu(40)
	var btn_beg: Button = beg.get("_butang")
	_semak(_butang.tooltip_text == "Open Bag" and not btn_beg.visible,
		"SP27: beg lebih dekat -> slot atas HUD jadi ikon beg, ikon perabot tersembunyi")
	beg.global_position = Vector2(0.0, 25.0)
	_storan.global_position = Vector2(0.0, 10.0)
	await _tunggu(80)
	beg.call("_kemas_kini_butang")
	await _tunggu(40)
	_semak(not btn_beg.visible and _butang.visible and _butang.tooltip_text == "Storage",
		"SP28: perabot lebih dekat -> slot atas HUD jadi ikon perabot, ikon beg tersembunyi")
	beg.queue_free()
	_matikan_dekat()
	await _tunggu(80)

# ==========================================================
# MP: pemain tempatan (meta local) mengawal ikon
# ==========================================================
func _uji_mp() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	# Pemain jauh lebih dekat dengan perabot; pemain tempatan di tempat lain.
	var jauh := _buat_pemain(Vector2(0.0, 5.0), "PemainJauh", false)
	_pemain.global_position = Vector2(0.0, 0.0)
	await get_tree().process_frame

	_storan.global_position = Vector2(0.0, 20.0)
	_storan.set("player_dekat", true)
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Storage",
		"MP1: pemain tempatan dekat Storage -> ikon Storage muncul")
	_butang.pressed.emit()
	_semak(_storan.get("menu_ui").visible,
		"MP2: tekan ikon membuka UI Storage dalam MP")
	_tutup_menu(_storan)
	_storan.set("player_dekat", false)
	jauh.global_position = Vector2(0.0, 20.0)
	await _tunggu(80)
	_semak(_butang.visible and _butang.tooltip_text == "Character",
		"MP3: hanya pemain jauh dekat perabot -> slot atas Character untuk pemain tempatan")

	# Kapal vs perabot dalam MP guna perbandingan jarak yang sama.
	_pemain.global_position = Vector2(0.0, 0.0)
	_kapal.global_position = Vector2(0.0, 40.0)
	_storan.global_position = Vector2(0.0, 10.0)
	_storan.set("player_dekat", true)
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(_butang.visible and not _kapal_btn.visible,
		"MP4: perabot lebih dekat -> ikon perabot menang dalam MP")
	_kapal.global_position = Vector2(0.0, 20.0)
	_storan.global_position = Vector2(0.0, 40.0)
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(_butang.tooltip_text == "Board" and not _kapal_btn.visible,
		"MP5: kapal lebih dekat -> slot atas HUD jadi Board dalam MP")
	_kapal.global_position = Vector2(1000.0, 0.0)
	_matikan_dekat()
	_kapal.call("_segarkan_butang")
	await _tunggu(80)
	_semak(not _kapal_btn.visible and _butang.visible and _butang.tooltip_text == "Character",
		"MP6: kapal dan perabot jauh -> slot atas Character, tiada ikon sasaran")
	jauh.queue_free()
	await _tunggu(60)

# ==========================================================
# Integrasi level_3: nod IkonInteraksi dibina oleh level
# ==========================================================
func _uji_level() -> void:
	NetworkManager.aktif = false
	var level := LEVEL_SCENE.instantiate()
	add_child(level)
	await get_tree().process_frame
	var ikon_level = level.get_node_or_null("IkonInteraksi")
	_semak(ikon_level != null and ikon_level.get("_butang") is Button,
		"L1: level_3 membina nod IkonInteraksi dengan butang ikon")
	level.queue_free()
	await _tunggu(60)
