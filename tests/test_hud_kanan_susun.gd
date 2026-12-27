extends Node2D

## Ujian regresi HUD kanan pemain (SP: default, MP: -- --mod=mp):
## - Susunan 7 butang dari atas: interaksi, inventori, tangan kanan, tangan
##   kiri, drone, backpack, attachment; saiz 46 x 46, jarak 4 px, lajur kanan.
## - Ikon interaksi berada di kedudukan sama dengan ikon Board kapal.
## - Ikon lalai 5 butang guna PNG glow biru yang dilampirkan.
## - Ikon bertukar kepada ikon item selepas equip (Gun, Drill, drone, backpack)
##   dan kembali kepada PNG lalai selepas unequip.
## - Klik setiap butang: inventori buka/tutup panel, tangan buka/tutup Tools /
##   Weapon, backpack buka/tutup Equipment, drone hidup/mati, attachment tiada
##   tindanan/ralat.
## - Set kapal (sihat, rosak, dipandu) menggantikan seluruh HUD kanan pemain;
##   set normal kembali bila kapal jauh / tidak dipandu.
## - Perabot dan beg berkongsi satu slot ikon interaksi; hanya yang paling
##   dekat dipaparkan, tidak bertindih.
## - MP guna pemain tempatan (meta local) dan mengabaikan pemain jauh.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const STORAGE := preload("res://scene/level_3/build_system/storage/Storage_Actual.tscn")
const BEG := preload("res://scene/level_3/build_system/beg/BegBarang.gd")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const IKON_INVENTORI := "res://scene/ui/ikon/butang_inventori_biru.png"
const IKON_TANGAN_KANAN := "res://scene/ui/ikon/butang_tangan_kanan.png"
const IKON_TANGAN_KIRI := "res://scene/ui/ikon/butang_tangan_kiri.png"
const IKON_DRONE_LALAI := "res://scene/ui/ikon/butang_drone.png"
const IKON_BACKPACK_LALAI := "res://scene/ui/ikon/butang_backpack.png"
const IKON_ATTACHMENT := "res://scene/ui/ikon/butang_attachment.png"
const IKON_DRONE := "res://scene/WeaponAttachment/Drone/Image_836.png"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const IKON_DRILL := "res://scene/Item/0045Drill/Image_drill.png"
const IKON_BACKPACK := "res://assets/aurora/icon_backpack.png"

var lulus: bool = true
var mp_mode: bool = false
var _dunia: Node2D = null
var _pemain: CharacterBody2D = null
var _pemain_jauh: CharacterBody2D = null
var _hud: CanvasLayer = null
var _inv_ui: Control = null
var _storan: Node2D = null
var _beg: Node2D = null
var _kapal: Node2D = null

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

func _ikon_btn(butang) -> String:
	if butang == null or not is_instance_valid(butang):
		return ""
	var ikon = butang.icon
	return ikon.resource_path if ikon is Texture2D else ""

func _buat_pemain(nama: String, pos: Vector2, tempatan: bool) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = nama
	p.add_to_group("Player")
	p.set_meta("local", tempatan)
	if not tempatan:
		p.set_meta("id_jauh", 1)
	_dunia.add_child(p)
	p.global_position = pos
	p.set_physics_process(false)
	p.set_process(false)
	return p

func _letak_storan(nilai: bool) -> void:
	if nilai:
		_storan.global_position = _pemain.global_position + Vector2(12.0, 0.0)
		_storan.set("player_dekat", true)
	else:
		_storan.global_position = Vector2(5000.0, 5000.0)
		_storan.set("player_dekat", false)

func _letak_kapal(dekat: bool) -> void:
	if dekat:
		_kapal.global_position = _pemain.global_position + Vector2(20.0, 0.0)
	else:
		_kapal.global_position = Vector2(6000.0, 6000.0)
	_kapal.call("_segarkan_butang")

func _jalankan_uji() -> void:
	NetworkManager.aktif = mp_mode
	_dunia = Node2D.new()
	_dunia.name = "DuniaUji"
	add_child(_dunia)

	# Panel Player Inventory sebenar (untuk butang inventori/tangan/backpack).
	var lapis_inv := CanvasLayer.new()
	lapis_inv.name = "CanvasLayerInventory"
	lapis_inv.layer = LapisanPanelUI.LAPIS_PANEL
	add_child(lapis_inv)
	_inv_ui = INVENTORI_UI.instantiate()
	_inv_ui.name = "Inventory"
	lapis_inv.add_child(_inv_ui)

	_pemain = _buat_pemain("PemainTempatan", Vector2(1000.0, 1000.0), true)
	if mp_mode:
		_pemain_jauh = _buat_pemain("PemainJauh", Vector2(1000.0, 1000.0), false)
	await get_tree().process_frame

	_hud = IKON.new()
	_hud.name = "IkonInteraksi"
	_dunia.add_child(_hud)
	await get_tree().process_frame
	var btn_interaksi: Button = _hud.get("_butang")
	var btn_inv: Button = _hud.get("_butang_inventori")
	var btn_kanan: Button = _hud.get("_butang_tangan_kanan")
	var btn_kiri: Button = _hud.get("_butang_tangan_kiri")
	var btn_drone: Button = _hud.get("_butang_drone")
	var btn_backpack: Button = _hud.get("_butang_backpack")
	var btn_attachment: Button = _hud.get("_butang_attachment")
	_inv_ui = get_node_or_null("CanvasLayerInventory/Inventory")
	if btn_inv != null and _inv_ui != null:
		btn_inv.set("inventory_ui", _inv_ui)

	var semua_ada: bool = btn_interaksi != null and btn_inv != null and btn_kanan != null \
		and btn_kiri != null and btn_drone != null and btn_backpack != null and btn_attachment != null
	_semak(semua_ada, "H0: 7 butang HUD kanan (interaksi, inventori, 5 slot) wujud")
	if not semua_ada:
		return

	# --- Perabot dekat supaya ikon interaksi kelihatan untuk semakan susunan ---
	_storan = STORAGE.instantiate()
	_dunia.add_child(_storan)
	await get_tree().process_frame
	var area_st := _storan.get_node_or_null("Area2D") as Area2D
	if area_st != null:
		area_st.monitoring = false
	_storan.set("player_dekat", false)
	_storan.global_position = Vector2(5000.0, 5000.0)
	_letak_storan(false)
	await _tunggu(80)
	var inv_tiada: Rect2 = btn_inv.get_global_rect()
	var kanan_tiada: Rect2 = btn_kanan.get_global_rect()
	_semak(not btn_interaksi.is_visible_in_tree(),
		"H0b: tiada perabot dekat -> ikon interaksi tersembunyi")
	_letak_storan(true)
	await _tunggu(80)

	var senarai: Array = [btn_interaksi, btn_inv, btn_kanan, btn_kiri, btn_drone, btn_backpack, btn_attachment]
	var nama_senarai: Array = ["interaksi", "inventori", "tangan kanan", "tangan kiri", "drone", "backpack", "attachment"]
	var rect0: Rect2 = btn_interaksi.get_global_rect()
	var susun_ok: bool = btn_interaksi.is_visible_in_tree()
	for i in senarai.size():
		var b: Button = senarai[i]
		var r: Rect2 = b.get_global_rect()
		var jangka_y: float = rect0.position.y + float(i) * (46.0 + 4.0)
		if not b.is_visible_in_tree() or b.disabled:
			susun_ok = false
		if absf(r.position.x - rect0.position.x) > 0.6 or absf(r.position.y - jangka_y) > 0.6:
			susun_ok = false
		if absf(r.size.x - 46.0) > 0.6 or absf(r.size.y - 46.0) > 0.6:
			susun_ok = false
	_semak(susun_ok, "H1: 7 butang tersusun menegak 46x46, jarak 4 px, lajur kanan sama")
	var lebar_skrin: float = get_viewport().get_visible_rect().size.x
	_semak(rect0.position.x > lebar_skrin * 0.5 and absf(rect0.end.x - (lebar_skrin - 12.0)) <= 0.6,
		"H1b: lajur HUD kanan berada di tepi kanan skrin (%s, lebar %.1f)" % [str(rect0), lebar_skrin])
	var inv_ada: Rect2 = btn_inv.get_global_rect()
	var kanan_ada: Rect2 = btn_kanan.get_global_rect()
	var slot1: Rect2 = btn_interaksi.get_global_rect()
	_semak(inv_ada.position.distance_to(inv_tiada.position) <= 0.6
			and kanan_ada.position.distance_to(kanan_tiada.position) <= 0.6
			and absf(inv_ada.position.y - (slot1.position.y + 46.0 + 4.0)) <= 0.6,
		"H1c: ikon interaksi di slot #1 tidak menolak inventori (#2) atau butang lain")
	var kolum_susun: VBoxContainer = _hud.get("_kolum") as VBoxContainer
	_semak(kolum_susun != null and kolum_susun.get_child(0) == _hud.get("_slot_interaksi")
			and kolum_susun.get_child(1) == btn_inv,
		"H1d: slot #1 interaksi dan slot #2 inventori kekal dalam lajur")

	# --- PNG lalai 5 butang + ikon inventori biru ---
	_semak(_ikon_btn(btn_inv) == IKON_INVENTORI,
		"H2: ikon inventori guna butang_inventori_biru.png (%s)" % _ikon_btn(btn_inv))
	var img_inv: Image = btn_inv.icon.get_image() if btn_inv.icon is Texture2D else null
	var biru_ok: bool = img_inv != null
	var sampel_biru: int = 0
	if img_inv != null:
		for y in range(0, img_inv.get_height(), 8):
			for x in range(0, img_inv.get_width(), 8):
				var c: Color = img_inv.get_pixel(x, y)
				if c.a > 0.8:
					sampel_biru += 1
					if c.b <= c.r + 0.15 or c.g <= c.r + 0.1:
						biru_ok = false
	_semak(biru_ok and sampel_biru > 100,
		"H2b: ikon inventori biru glow, bukan hijau (%d sampel)" % sampel_biru)
	_semak(_ikon_btn(btn_kanan) == IKON_TANGAN_KANAN,
		"H3: butang tangan kanan lalai guna butang_tangan_kanan.png (%s)" % _ikon_btn(btn_kanan))
	_semak(_ikon_btn(btn_kiri) == IKON_TANGAN_KIRI,
		"H4: butang tangan kiri lalai guna butang_tangan_kiri.png (%s)" % _ikon_btn(btn_kiri))
	_semak(_ikon_btn(btn_drone) == IKON_DRONE_LALAI,
		"H5: butang drone lalai guna butang_drone.png (%s)" % _ikon_btn(btn_drone))
	_semak(_ikon_btn(btn_backpack) == IKON_BACKPACK_LALAI,
		"H6: butang backpack lalai guna butang_backpack.png (%s)" % _ikon_btn(btn_backpack))
	_semak(_ikon_btn(btn_attachment) == IKON_ATTACHMENT,
		"H7: butang attachment lalai guna butang_attachment.png (%s)" % _ikon_btn(btn_attachment))

	# --- Kapal sihat dekat: set kapal ganti seluruh HUD kanan ---
	_letak_storan(false)
	_kapal = SHIP.instantiate()
	_dunia.add_child(_kapal)
	await get_tree().process_frame
	_kapal.set_physics_process(false)
	_kapal.set_process(false)
	_kapal.global_position = Vector2(6000.0, 6000.0)
	_kapal.call("_segarkan_butang")
	await _tunggu(40)
	_letak_kapal(true)
	await _tunggu(320)
	var board: Button = _kapal.get("_butang_board")
	var rect_board: Rect2 = board.get_global_rect() if board != null else Rect2()
	var kolum: VBoxContainer = _hud.get("_kolum")
	var set_kapal_ok: bool = board != null and board.visible and kolum != null and not kolum.visible
	for b in [btn_inv, btn_kanan, btn_kiri, btn_drone, btn_backpack, btn_attachment]:
		if (b as Button).is_visible_in_tree():
			set_kapal_ok = false
	_semak(set_kapal_ok, "H8: kapal sihat dekat -> set kapal aktif, HUD kanan pemain tersembunyi")

	# --- Kapal jauh: set normal kembali; ikon interaksi sama kedudukan Board ---
	_letak_kapal(false)
	_letak_storan(true)
	await _tunggu(320)
	_semak(kolum != null and kolum.visible and btn_inv.is_visible_in_tree() and btn_interaksi.is_visible_in_tree(),
		"H9: kapal jauh -> set HUD kanan pemain kembali")
	var rect_ikon: Rect2 = btn_interaksi.get_global_rect()
	_semak(rect_ikon.position.distance_to(rect_board.position) <= 0.6
			and rect_ikon.size.distance_to(rect_board.size) <= 0.6,
		"H10: ikon interaksi atas sama kedudukan/saiz dengan ikon Board kapal (%s vs %s)"
		% [str(rect_ikon), str(rect_board)])
	# Saiz, jidar ikon dan jarak semua butang HUD kanan pemain sama dengan HUD kapal.
	var kolum_ship: VBoxContainer = _kapal.find_child("ButangSisi", true, false) as VBoxContainer
	var gaya_board: StyleBoxFlat = board.get_theme_stylebox("normal") as StyleBoxFlat
	var gaya_sama: bool = kolum != null and kolum_ship != null and gaya_board != null \
		and kolum.get_theme_constant("separation") == kolum_ship.get_theme_constant("separation")
	if gaya_sama:
		for b in senarai:
			var g: StyleBoxFlat = (b as Button).get_theme_stylebox("normal") as StyleBoxFlat
			var r: Rect2 = (b as Button).get_global_rect()
			if g == null or absf(r.size.x - rect_board.size.x) > 0.6 \
					or absf(r.size.y - rect_board.size.y) > 0.6:
				gaya_sama = false
				continue
			for sisi in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				if absf(g.get_content_margin(sisi) - gaya_board.get_content_margin(sisi)) > 0.1:
					gaya_sama = false
			if g.border_width_left != gaya_board.border_width_left \
					or g.corner_radius_top_left != gaya_board.corner_radius_top_left:
				gaya_sama = false
	_semak(gaya_sama,
		"H10b: saiz 46x46, jidar ikon 8 dan jarak 4 semua butang HUD kanan pemain sama dengan HUD kapal")

	# --- Kapal rosak dekat: set kapal juga ganti (Scrap) ---
	_letak_storan(false)
	_kapal.set("_rosak", true)
	_letak_kapal(true)
	await _tunggu(320)
	var btn_scrap: Button = _kapal.get("_butang_scrap")
	_semak(kolum != null and not kolum.visible and btn_scrap != null and btn_scrap.visible
			and not btn_inv.is_visible_in_tree() and not btn_attachment.is_visible_in_tree(),
		"H11: kapal rosak dekat -> set kapal (Scrap) menggantikan HUD kanan pemain")
	_letak_kapal(false)
	await _tunggu(320)
	_semak(kolum != null and kolum.visible and btn_inv.is_visible_in_tree(),
		"H12: kapal rosak jauh -> set HUD kanan pemain kembali")

	# --- Memandu kapal (walaupun jauh): set kapal aktif ---
	_kapal.set("_rosak", false)
	_kapal.set("_dipandu", true)
	_kapal.call("_segarkan_butang")
	await _tunggu(320)
	_semak(kolum != null and not kolum.visible,
		"H13: memandu kapal -> HUD kanan pemain tersembunyi (set kapal aktif)")
	_kapal.set("_dipandu", false)
	_kapal.call("_segarkan_butang")
	await _tunggu(320)
	_semak(kolum != null and kolum.visible,
		"H14: berhenti memandu kapal -> HUD kanan pemain kembali")

	# --- Perabot vs beg: satu slot ikon interaksi, paling dekat menang ---
	_beg = BEG.spawn(_dunia, _pemain.global_position + Vector2(8.0, 0.0), [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 1},
	])
	_letak_storan(false)
	_storan.global_position = _pemain.global_position + Vector2(15.0, 0.0)
	_storan.set("player_dekat", true)
	await _tunggu(140)
	var btn_beg: Button = _beg.get("_butang") if _beg != null else null
	_semak(btn_beg != null and btn_beg.visible and not btn_interaksi.visible,
		"H15: beg lebih dekat daripada perabot -> ikon beg sahaja (tiada tindih)")
	_beg.global_position = _pemain.global_position + Vector2(22.0, 0.0)
	await _tunggu(140)
	_semak(btn_interaksi.visible and btn_beg != null and not btn_beg.visible,
		"H16: perabot lebih dekat daripada beg -> ikon perabot sahaja (tiada tindih)")
	_semak(not (btn_interaksi.visible and btn_beg != null and btn_beg.visible),
		"H17: ikon perabot dan ikon beg tidak pernah kelihatan serentak")
	_beg.queue_free()
	_beg = null
	_letak_storan(false)
	await _tunggu(100)

	# --- Ikon item selepas equip (MP: pemain jauh tidak mempengaruhi) ---
	if mp_mode and _pemain_jauh != null:
		EquipSenjataRef.set_slot(_pemain_jauh, "right_hand", "item_0043")
		EquipSenjataRef.set_slot(_pemain_jauh, "left_hand", "item_0043")
		EquipSenjataRef.set_slot(_pemain_jauh, "drone", "drone_ringan")
		EquipAuroraRef.set_slot_items(_pemain_jauh, {"backpack": "item_0042"})
		await _tunggu(60)
		_semak(_ikon_btn(btn_kanan) == IKON_TANGAN_KANAN and _ikon_btn(btn_kiri) == IKON_TANGAN_KIRI
				and _ikon_btn(btn_drone) == IKON_DRONE_LALAI
				and _ikon_btn(btn_backpack) == IKON_BACKPACK_LALAI,
			"H18: MP mengabaikan equip pemain jauh; ikon kekal lalai")

	EquipSenjataRef.set_slot(_pemain, "right_hand", "item_0043")
	EquipSenjataRef.set_slot(_pemain, "left_hand", "item_0045")
	await _tunggu(80)
	_semak(_ikon_btn(btn_kanan) == IKON_GUN,
		"H19: tangan kanan selepas equip Gun -> ikon pistol (%s)" % _ikon_btn(btn_kanan))
	_semak(_ikon_btn(btn_kiri) == IKON_DRILL,
		"H20: tangan kiri selepas equip Drill -> ikon gerudi (%s)" % _ikon_btn(btn_kiri))
	EquipSenjataRef.set_slot(_pemain, "right_hand", "")
	EquipSenjataRef.set_slot(_pemain, "left_hand", "")
	await _tunggu(80)
	_semak(_ikon_btn(btn_kanan) == IKON_TANGAN_KANAN and _ikon_btn(btn_kiri) == IKON_TANGAN_KIRI,
		"H21: unequip tangan -> PNG glow biru lalai kembali")

	EquipSenjataRef.set_slot(_pemain, "drone", "drone_ringan")
	EquipAuroraRef.set_slot_items(_pemain, {"backpack": "item_0042"})
	await _tunggu(80)
	_semak(_ikon_btn(btn_drone) == IKON_DRONE,
		"H22: drone selepas equip -> ikon dron (%s)" % _ikon_btn(btn_drone))
	_semak(_ikon_btn(btn_backpack) == IKON_BACKPACK,
		"H23: backpack selepas equip -> ikon jetpack (%s)" % _ikon_btn(btn_backpack))

	# --- Klik setiap butang ---
	btn_inv.pressed.emit()
	await _tunggu(100)
	_semak(_inv_ui.visible and str(_inv_ui.get("_mod")) == "pemain",
		"H24: klik butang inventori membuka panel Inventory")
	_semak(not btn_inv.is_visible_in_tree(),
		"H24b: panel inventori penuh menyembunyikan HUD kanan pemain")
	btn_inv.pressed.emit()
	await _tunggu(100)
	_semak(not _inv_ui.visible and btn_inv.is_visible_in_tree(),
		"H25: klik butang inventori lagi menutup panel; HUD kanan kembali")

	var panel_expand: PanelContainer = _hud.get("_panel_expand") as PanelContainer
	btn_kanan.pressed.emit()
	await _tunggu(80)
	_semak(panel_expand != null and panel_expand.visible and str(_hud.get("_slot_expand")) == "right_hand"
			and not _inv_ui.visible,
		"H26: klik butang tangan kanan membuka panel expand tangan kanan (bukan panel penuh)")
	btn_kanan.pressed.emit()
	await _tunggu(60)
	_semak(panel_expand != null and not panel_expand.visible,
		"H26b: klik butang tangan kanan lagi menutup panel expand")

	btn_kiri.pressed.emit()
	await _tunggu(80)
	_semak(panel_expand != null and panel_expand.visible and str(_hud.get("_slot_expand")) == "left_hand",
		"H27: klik butang tangan kiri membuka panel expand tangan kiri")
	btn_kiri.pressed.emit()
	await _tunggu(60)
	_semak(panel_expand != null and not panel_expand.visible,
		"H27b: klik butang tangan kiri lagi menutup panel expand")

	btn_backpack.pressed.emit()
	await _tunggu(80)
	_semak(panel_expand != null and panel_expand.visible and str(_hud.get("_slot_expand")) == "backpack"
			and not _inv_ui.visible,
		"H28: klik butang backpack membuka panel expand backpack")
	btn_backpack.pressed.emit()
	await _tunggu(60)
	_semak(panel_expand != null and not panel_expand.visible,
		"H28b: klik butang backpack lagi menutup panel expand")

	btn_attachment.pressed.emit()
	await _tunggu(80)
	var mesej_att: Label = null
	if panel_expand != null:
		var senarai_att = _hud.get("_senarai_expand")
		if senarai_att != null:
			mesej_att = senarai_att.get_node_or_null("MesejKosong") as Label
	_semak(panel_expand != null and panel_expand.visible
			and str(_hud.get("_slot_expand")) == "attachment"
			and mesej_att != null and mesej_att.text.contains("No attachments")
			and not _inv_ui.visible,
		"H29: klik butang attachment buka panel expand kosong dengan mesej ringkas")
	btn_attachment.pressed.emit()
	await _tunggu(60)

	# Drone: tekan hidup, ikon glow dan panel expand dron dibuka; tekan lagi
	# mati, ikon dron kembali dan panel expand ditutup.
	btn_drone.pressed.emit()
	await _tunggu(150)
	var dron_aktif: int = int(btn_drone.get("active_index"))
	var ikon_hidup = btn_drone.icon
	_semak(dron_aktif == 0 and ikon_hidup != null and ikon_hidup.resource_path != IKON_DRONE
			and panel_expand != null and panel_expand.visible
			and str(_hud.get("_slot_expand")) == "drone",
		"H30: klik butang drone menghidupkan drone, ikon menyala dan panel expand dron dibuka (index=%d)" % dron_aktif)
	btn_drone.pressed.emit()
	await _tunggu(150)
	_semak(int(btn_drone.get("active_index")) == -1 and _ikon_btn(btn_drone) == IKON_DRONE
			and panel_expand != null and not panel_expand.visible,
		"H31: klik butang drone lagi mematikan drone, ikon dron kembali dan panel expand ditutup")
	EquipSenjataRef.set_slot(_pemain, "drone", "")
	EquipAuroraRef.set_slot_items(_pemain, {"backpack": ""})
	await _tunggu(80)
	_semak(_ikon_btn(btn_drone) == IKON_DRONE_LALAI and _ikon_btn(btn_backpack) == IKON_BACKPACK_LALAI,
		"H32: unequip drone/backpack -> PNG glow biru lalai kembali")

	if _kapal != null and is_instance_valid(_kapal):
		_kapal.queue_free()
	if _storan != null and is_instance_valid(_storan):
		_storan.queue_free()

func _jalan() -> void:
	await get_tree().process_frame
	await _jalankan_uji()
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
