extends Node2D

## Ujian regresi MP (iPhone): preview perabot mesti ikut drag sentuh yang sama
## seperti SP. Klien MP diuji dengan level_3 sebenar dan flow UI sebenar.
## Kes yang dilindungi:
## - Drag kecil berulang (2 px/event) tidak hilang kena grid snap.
## - Preview tidak hilang / bertukar jadi plan semasa drag.
## - Lepas jari selepas drag bukan tap (tidak membina plan di posisi lama).
## - Lepas jauh tanpa event drag tetap bukan tap.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const SEL: float = 16.0

class RancanganPalsu extends Node:
	var aktif: bool = true
	func mulakan() -> bool:
		aktif = true
		return true

var lulus: bool = true
var _level: Node = null

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _pemain() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and bool(p.get_meta("local", false)):
			return p
	return null

func _tekan(pos: Vector2, pressed: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)

func _drag(pos: Vector2, rel: Vector2, index: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = rel
	get_viewport().push_input(e, true)

func _skrin(p: Node2D) -> Vector2:
	return get_viewport().get_canvas_transform() * p.global_position

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	# Mod klien MP tanpa sambungan rangkaian sebenar: level_3 guna laluan MP
	# (MultiplayerWorld, pemain tempatan MP, tiada save SP).
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	if NetworkManager.user_id == "":
		NetworkManager.user_id = "uji_mp_drag"
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir:
		if _pemain() != null and get_tree().get_first_node_in_group("BuildSystem") != null:
			break
		await get_tree().process_frame
	await _tunggu(400)

	var bm: Node = get_node("/root/BuildManager")
	bm.call("tamatkan_pembinaan")
	var pemain := _pemain()
	var bs = get_tree().get_first_node_in_group("BuildSystem")
	_semak(bs != null and pemain != null and _level.has_node("MultiplayerWorld"),
		"MP1: level_3 mod MP dan pemain tempatan wujud")
	if bs == null or pemain == null:
		_selesai()
		return
	pemain.set_meta("dalam_kapal", false)
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	pemain.set_physics_process(false)
	# Ujian guna input sentuh, bukan tetikus.
	bm.set("guna_mouse", false)

	bs.call("_on_build_button_pressed")
	await _tunggu(250)
	var items: Control = bs.get("items_panel")
	var btn: Button = items.find_child("PowerInverterButton", true, false) if items != null else null
	_semak(bool(bs.get("menu_terbuka")) and btn != null, "MP2: senarai perabot MP terbuka")
	if btn == null:
		_selesai()
		return
	btn.call("_pressed")
	await _tunggu(260)
	var h: Node2D = bm.get("hologram_aktif")
	_semak(bool(bm.get("mod_pembinaan")) and is_instance_valid(h),
		"MP3: pilih Power Inverter -> preview MP wujud")
	if not is_instance_valid(h):
		_selesai()
		return

	var vp: Vector2 = get_viewport().get_visible_rect().size
	var pos: Vector2 = vp * 0.5
	var skrin0: Vector2 = _skrin(h)
	_tekan(pos, true)
	await get_tree().process_frame
	# 60 event kecil (2 px setiap satu) = 120 px ke kanan, macam drag iPhone.
	for i in 60:
		pos += Vector2(2.0, 0.0)
		_drag(pos, Vector2(2.0, 0.0))
		await get_tree().process_frame
	var masih_preview: bool = bool(bm.get("mod_pembinaan")) \
		and is_instance_valid(h) and bm.get("hologram_aktif") == h
	var skrin_h: Vector2 = _skrin(h)
	var gerak_skrin: float = skrin_h.x - skrin0.x
	# Snap grid: preview boleh lewat sehingga satu sel (16 px) dari jari.
	_semak(masih_preview,
		"MP4: preview kekal semasa drag kecil berulang")
	_semak(gerak_skrin >= 88.0 and gerak_skrin <= 136.0,
		"MP5: preview ikut jari dalam MP (gerak %.1f px, sasaran 120 px)" % gerak_skrin)
	_semak(absf(skrin_h.y - skrin0.y) <= 16.0,
		"MP6: preview kekal pada baris grid yang betul (beza y %.1f px)" % (skrin_h.y - skrin0.y))
	var h_selepas_drag: Vector2 = h.global_position
	_tekan(pos, false)
	await _tunggu(150)
	_semak(bool(bm.get("mod_pembinaan")) and is_instance_valid(h)
		and bm.get("hologram_aktif") == h and h.global_position.distance_to(h_selepas_drag) <= 0.01,
		"MP7: lepas jari selepas drag tidak membina/menghilangkan preview")

	# Lepas jauh tanpa event drag (event drag hilang): masih bukan tap.
	var pos2: Vector2 = vp * 0.5
	_tekan(pos2, true)
	await get_tree().process_frame
	_tekan(pos2 + Vector2(80.0, 0.0), false)
	await _tunggu(150)
	_semak(bool(bm.get("mod_pembinaan")) and is_instance_valid(h)
		and bm.get("hologram_aktif") == h,
		"MP8: lepas jauh tanpa event drag tidak dianggap tap bina")

	# Tap ringkas tanpa gerak masih memanggil aliran letak plan (fungsi asal).
	# Guna rancangan palsu supaya ujian tidak bergantung pada zon lantai.
	var rancangan_palsu := RancanganPalsu.new()
	h.add_child(rancangan_palsu)
	h.set("rancangan", rancangan_palsu)
	h.set_physics_process(false)
	h.set("boleh_pasang", true)
	var skrin_sebelum_tap: Vector2 = _skrin(h)
	_tekan(skrin_sebelum_tap, true)
	await get_tree().process_frame
	_tekan(skrin_sebelum_tap, false)
	await _tunggu(150)
	_semak((not bool(bm.get("mod_pembinaan"))) and not (bm.get("hologram_aktif") == h),
		"MP9: tap ringkas masih meletak plan seperti SP")

	_selesai()

func _selesai() -> void:
	var bm: Node = get_node("/root/BuildManager")
	bm.call("tamatkan_pembinaan")
	NetworkManager.aktif = false
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
	print("UJIAN SENTUH DRAG PREVIEW MP: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
