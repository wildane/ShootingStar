extends Node2D

## Ujian regresi bug relog MP HUD kanan:
## - Kunci UI mati tersangkut dibersihkan bila vital server sahkan pemain hidup
##   (relog/spawn hidup), jadi panel expand boleh dibuka.
## - Pemain mati tanpa respawn kekal dikunci dan overlay Respawn muncul.
## - Panel expand dibina semula bila HUD belum siap dan senarai disegarkan bila
##   pemain tempatan ditetapkan lepas relog.
## - Data inventori server yang tiba lepas panel terbuka menyegarkan senarai
##   melalui isyarat inventory_dikemaskini yang sama (SP/MP).
## - SP kekal sama: expand buka/tutup dan senarai ikut slot.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_KAPAK := "res://scene/Item/0044Pickaxe/Image_pickaxe.png"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_BACKPACK := "res://assets/aurora/icon_backpack.png"

var lulus: bool = true
var _hud: CanvasLayer = null
var _pemain: CharacterBody2D = null

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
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

func _tunggu_syarat(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _sedia_pemain(pos: Vector2, local: bool = true) -> CharacterBody2D:
	var p := PLAYER_SCENE.instantiate() as CharacterBody2D
	p.set_meta("local", local)
	if not local:
		p.set_meta("id_jauh", 1)
	add_child(p)
	p.global_position = pos
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
		sm.set_process_unhandled_input(false)
		sm.set_process_input(false)
	var hc = p.get_node_or_null("HealthComponent")
	if hc != null:
		hc.set("hp", int(hc.get("max_hp")))
		hc.set("is_dead", false)
	var rc = p.get_node_or_null("RespawnComponent")
	if rc != null:
		rc.set("respawn_delay", 0.0)
	return p

func _inv():
	return get_node_or_null("/root/InventoryManager")

func _item(id: String, nama: String, ikon_path: String, kuantiti: int = 1) -> Dictionary:
	var tex = load(ikon_path) if ResourceLoader.exists(ikon_path) else null
	return {
		"id": id, "nama": nama, "ikon": tex, "ikon_path": ikon_path,
		"scene_path": "", "kuantiti": kuantiti,
	}

func _set_inv(senarai: Array) -> void:
	var inv = _inv()
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	inv.inventory_dikemaskini.emit()

## Tiru laluan MP: MultiplayerWorld._isikan_beg_daripada_server ganti senarai
## dalam objek yang sama dan pancar isyarat inventori sedia ada.
func _inventori_server_tiba(senarai: Array) -> void:
	var inv = _inv()
	var lama: Array = inv.senarai_barang
	inv.set("_memulihkan", true)
	lama.clear()
	for e in senarai:
		lama.append(e.duplicate(true))
	inv.emit_signal("inventory_dikemaskini")
	inv.set("_memulihkan", false)

func _panel() -> Control:
	var p = _hud.get("_panel_expand")
	return p as Control if p != null and is_instance_valid(p) else null

func _panel_terbuka() -> bool:
	var p: Control = _panel()
	return p != null and p.visible

func _slot() -> String:
	return str(_hud.get("_slot_expand"))

func _grid_ids() -> Array:
	var hasil: Array = []
	var grid = _hud.get("_grid_expand")
	if grid == null or not is_instance_valid(grid):
		return hasil
	for anak in grid.get_children():
		if anak is Button and str(anak.name).begins_with("Item_"):
			hasil.append(str(anak.name).trim_prefix("Item_"))
	return hasil

func _blok() -> CanvasLayer:
	return get_tree().get_first_node_in_group(LapisanPanelUI.GRUP_PENGHADANG_MATI) as CanvasLayer

func _klik_slot(slot: String) -> void:
	var b: Button = null
	match slot:
		"right_hand": b = _hud.get("_butang_tangan_kanan") as Button
		"left_hand": b = _hud.get("_butang_tangan_kiri") as Button
		"drone": b = _hud.get("_butang_drone") as Button
		"backpack": b = _hud.get("_butang_backpack") as Button
		"attachment": b = _hud.get("_butang_attachment") as Button
	if b != null and is_instance_valid(b):
		b.pressed.emit()

func _senarai_penuh() -> Array:
	return [
		_item("item_0043", "Basic EVA Blaster", IKON_GUN),
		_item("item_0044", "Pickaxe", IKON_KAPAK),
		_item("item_0045", "Drill", IKON_DRILL),
		_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE),
		_item("item_0042", "EVA Jetpack", IKON_BACKPACK),
	]

func _jalan() -> void:
	await get_tree().process_frame
	_set_inv(_senarai_penuh())
	_pemain = _sedia_pemain(Vector2(1000.0, 1000.0), true)
	_hud = IKON.new()
	_hud.name = "IkonInteraksi"
	add_child(_hud)
	await _tunggu(120)

	# --- 1) SP kekal sama ---
	_klik_slot("right_hand")
	await _tunggu(80)
	var ids: Array = _grid_ids()
	_semak(_panel_terbuka() and _slot() == "right_hand"
			and ids.has("item_0043") and ids.has("item_0045")
			and not ids.has("item_0042"),
		"R1: SP expand tangan kanan buka dengan senarai alat tangan (%s)" % str(ids))
	_klik_slot("right_hand")
	await _tunggu(80)
	_semak(not _panel_terbuka(), "R1b: SP tekanan kedua tutup panel expand")
	LapisanPanelUI.kunci_ui_mati(self)
	_klik_slot("right_hand")
	await _tunggu(40)
	_semak(LapisanPanelUI.ui_dikunci(self) and not _panel_terbuka(),
		"R1c: SP kunci UI mati masih menyekat expand")
	LapisanPanelUI.buka_kunci_ui_mati(self)
	_klik_slot("right_hand")
	await _tunggu(80)
	_semak(_panel_terbuka(), "R1d: SP buka kunci UI hidupkan semula expand")
	_klik_slot("right_hand")
	await _tunggu(60)

	# --- 2) MP: kunci UI mati tersangkut + relog/spawn hidup ---
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	var hc = _pemain.get_node("HealthComponent")
	var rc = _pemain.get_node("RespawnComponent")
	hc.set("rangkaian", true)
	LapisanPanelUI.kunci_ui_mati(self)
	await _tunggu(40)
	_semak(LapisanPanelUI.ui_dikunci(self) and _blok() != null,
		"R2: simulasi kunci UI mati tersangkut selepas relog")
	_klik_slot("right_hand")
	await _tunggu(40)
	_semak(not _panel_terbuka(), "R2b: expand tersekat semasa kunci tersangkut")
	# Vital server sahkan karakter masih hidup (relog/spawn hidup).
	hc.call("pakai_hp_server", int(hc.get("max_hp")), false, 0.0)
	await _tunggu(60)
	_semak(not LapisanPanelUI.ui_dikunci(self) and _blok() == null,
		"R2c: vital hidup membersihkan kunci UI mati tersangkut dan penghadang")
	_klik_slot("right_hand")
	await _tunggu(80)
	_semak(_panel_terbuka() and _slot() == "right_hand" and _grid_ids().has("item_0043"),
		"R2d: selepas relog hidup, butang HUD kanan buka panel expand dengan senarai")
	_klik_slot("right_hand")
	await _tunggu(60)

	# --- 3) Pemain mati tanpa respawn: kekal dikunci + overlay Respawn ---
	hc.call("pakai_hp_server", 0, true, 0.05)
	await _tunggu(60)
	_semak(LapisanPanelUI.ui_dikunci(self) and _blok() != null and bool(hc.get("is_dead")),
		"R3: vital mati mengunci UI dan penghadang kekal")
	_klik_slot("backpack")
	await _tunggu(40)
	_semak(not _panel_terbuka(), "R3b: expand tidak boleh dibuka semasa pemain mati")
	var popup: bool = await _tunggu_syarat(1200, func(): return bool(rc.get("_is_respawning")))
	var btn_respawn: Button = rc.get("_respawn_button") as Button
	_semak(popup and btn_respawn != null,
		"R3c: overlay Respawn muncul seperti biasa semasa mati tanpa respawn")
	_semak(LapisanPanelUI.ui_dikunci(self) and not _panel_terbuka(),
		"R3d: UI masih terkunci semasa overlay Respawn terbuka")
	# Server sahkan respawn/hidup: kunci dibuka, popup ditutup, expand boleh dibuka.
	hc.call("pakai_hp_server", int(hc.get("max_hp")), false, 0.0)
	await _tunggu(80)
	_semak(not LapisanPanelUI.ui_dikunci(self) and not bool(hc.get("is_dead"))
			and rc.get("_canvas_layer") == null and _blok() == null,
		"R3e: vital hidup selepas respawn buka kunci dan tutup overlay Respawn")
	_klik_slot("backpack")
	await _tunggu(80)
	_semak(_panel_terbuka() and _slot() == "backpack" and _grid_ids().has("item_0042"),
		"R3f: selepas respawn, butang backpack buka panel expand")

	# --- 4) Data inventori server tiba lepas panel terbuka ---
	_inventori_server_tiba([
		_item("item_0044", "Pickaxe", IKON_KAPAK),
		_item("item_0042", "EVA Jetpack", IKON_BACKPACK),
	])
	await _tunggu(80)
	var ids_server: Array = _grid_ids()
	_semak(_panel_terbuka() and _slot() == "backpack"
			and ids_server.has("item_0042") and not ids_server.has("item_0043")
			and not ids_server.has("drone_ringan"),
		"R4: data inventori server tiba lepas panel terbuka menyegarkan senarai (%s)" % str(ids_server))
	# Data tiba semasa tindakan expand: segar semula ditangguhkan, kemudian jalan.
	_klik_slot("drone")
	await _tunggu(60)
	_semak(_panel_terbuka() and _slot() == "drone" and _grid_ids().is_empty(),
		"R4b: slot drone tiada item drone sebelum data server tiba")
	_hud.set("_dalam_tindakan_expand", true)
	_inventori_server_tiba([_item("drone_ringan", "Mk I Combat Drone", IKON_DRONE)])
	await _tunggu(40)
	_semak(bool(_hud.get("_perlu_segar_expand")) and not _grid_ids().has("drone_ringan"),
		"R4c: isyarat inventori semasa tindakan expand ditangguhkan (tiada rebuild semasa tekan)")
	_hud.set("_dalam_tindakan_expand", false)
	await _tunggu(80)
	var ids_drone: Array = _grid_ids()
	_semak(ids_drone.has("drone_ringan"),
		"R4d: senarai disegarkan selepas tindakan expand selesai (%s)" % str(ids_drone))

	# --- 5) HUD/panel belum siap: expand dibina dan dibuka bila input tiba ---
	_klik_slot("backpack")
	await _tunggu(60)
	var panel_lama: Control = _panel()
	if panel_lama != null:
		_hud.remove_child(panel_lama)
		panel_lama.queue_free()
	_hud.set("_panel_expand", null)
	_klik_slot("drone")
	await _tunggu(80)
	_semak(_panel_terbuka() and _slot() == "drone" and _grid_ids().has("drone_ringan"),
		"R5: panel expand dibina semula dan dibuka bila HUD belum siap")

	# --- 6) Pemain tempatan ditetapkan lepas relog: expand segar semula ---
	_klik_slot("drone")
	await _tunggu(60)
	_set_inv(_senarai_penuh())
	EquipSenjataRef.set_slot(_pemain, "right_hand", "item_0045")
	_klik_slot("right_hand")
	await _tunggu(80)
	var btn_unequip: Button = _hud.get("_butang_unequip") as Button
	_semak(_panel_terbuka() and btn_unequip != null and not btn_unequip.disabled,
		"R6: pemain lama equip Drill -> tile Unequip aktif")
	_pemain.queue_free()
	_pemain = null
	await _tunggu(80)
	_semak(_panel_terbuka() and _slot() == "right_hand",
		"R6b: panel expand kekal terbuka sementara menunggu pemain tempatan baharu")
	_pemain = _sedia_pemain(Vector2(1100.0, 1000.0), true)
	await _tunggu(120)
	_semak(_panel_terbuka() and btn_unequip != null and btn_unequip.disabled,
		"R6c: pemain tempatan baharu ditetapkan -> senarai/Unequip disegarkan ikut pemain baharu")
	_klik_slot("right_hand")
	await _tunggu(80)
	_semak(not _panel_terbuka(), "R6d: butang HUD kanan masih boleh tutup panel selepas relog")

	# Bersihkan.
	LapisanPanelUI.buka_kunci_ui_mati(self)
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	if _hud != null and is_instance_valid(_hud):
		_hud.queue_free()
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	await get_tree().process_frame
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
