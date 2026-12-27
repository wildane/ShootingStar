extends Node2D

## Ujian regresi HUD kanan pemain (SP: default, MP: -- --mod=mp):
## - Susunan 7 butang dari atas: interaksi, inventori, tangan kanan, tangan
##   kiri, drone, backpack, attachment; slot atas 46 x 46, 6 butang bawah
##   38 x 38 (ikon visual 22 px sama HUD kapal), jarak rapat -8 px, ikon
##   slot atas tidak berganjak, lajur kanan berpusat menegak pada skrin.
## - Saiz dan tepi kanan ikon interaksi sama dengan ikon Board kapal.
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
const IKON_BERAT := "res://scene/ui/ikon/weight_icon.png"
const SELA_BUTANG_PEMAIN := -8.0
const SAIZ_BUTANG_ATAS := 46.0
const SAIZ_BUTANG_BAWAH := 38.0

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

func _warna_dominan(tex: Texture2D) -> Color:
	if tex == null:
		return Color(0, 0, 0, 0)
	var img: Image = tex.get_image()
	if img == null:
		return Color(0, 0, 0, 0)
	var kira: Dictionary = {}
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.98:
				continue
			var kunci: int = (roundi(c.r * 255.0) << 16) | (roundi(c.g * 255.0) << 8) | roundi(c.b * 255.0)
			kira[kunci] = int(kira.get(kunci, 0)) + 1
	var terbaik: int = 0
	var bilangan: int = -1
	for k in kira.keys():
		if int(kira[k]) > bilangan:
			bilangan = int(kira[k])
			terbaik = int(k)
	return Color(float((terbaik >> 16) & 255) / 255.0, float((terbaik >> 8) & 255) / 255.0, float(terbaik & 255) / 255.0, 1.0)

func _semak_ikon_cyan() -> void:
	var berat := load(IKON_BERAT) as Texture2D
	var sasaran: Color = _warna_dominan(berat)
	var ok: bool = berat != null and sasaran.a > 0.9
	var butiran: Array = []
	for laluan in [IKON_TANGAN_KANAN, IKON_TANGAN_KIRI, IKON_DRONE_LALAI,
			IKON_BACKPACK_LALAI, IKON_ATTACHMENT]:
		var tex := load(laluan) as Texture2D
		var img: Image = tex.get_image() if tex != null else null
		if img == null:
			ok = false
			continue
		var dominan: Color = _warna_dominan(tex)
		var putih: int = 0
		var fringe: int = 0
		for y in img.get_height():
			for x in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a <= 0.002:
					continue
				if c.r > 0.86 and c.g > 0.86 and c.b > 0.86:
					putih += 1
				if c.r > sasaran.r + 0.06:
					fringe += 1
		if absf(dominan.r - sasaran.r) > 0.025 or absf(dominan.g - sasaran.g) > 0.025 \
				or absf(dominan.b - sasaran.b) > 0.025 or putih > 0 or fringe > 0:
			ok = false
		butiran.append("%s=%s" % [laluan.get_file(), dominan.to_html(false)])
	_semak(ok, "H2c: 5 PNG slot guna cyan weight_icon.png tanpa white fringe (%s)" % str(butiran))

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
	_semak(btn_interaksi.is_visible_in_tree() and btn_interaksi.tooltip_text == "Character"
			and _ikon_btn(btn_interaksi).ends_with("ikon_pemain_biru.png")
			and btn_inv.is_visible_in_tree() and btn_inv.tooltip_text == "Equipment"
			and _ikon_btn(btn_inv).ends_with("btn_equipment.png"),
		"H0b: tiada perabot/kapal dekat -> slot atas ikon astronaut, slot kedua butang Equipment")
	_letak_storan(true)
	await _tunggu(80)

	var senarai: Array = [btn_interaksi, btn_inv, btn_kanan, btn_kiri, btn_drone, btn_backpack, btn_attachment]
	var nama_senarai: Array = ["interaksi", "inventori", "tangan kanan", "tangan kiri", "drone", "backpack", "attachment"]
	var rect0: Rect2 = btn_interaksi.get_global_rect()
	var susun_ok: bool = btn_interaksi.is_visible_in_tree() \
			and absf(rect0.size.x - SAIZ_BUTANG_ATAS) <= 0.6 \
			and absf(rect0.size.y - SAIZ_BUTANG_ATAS) <= 0.6
	for i in senarai.size():
		var b: Button = senarai[i]
		var r: Rect2 = b.get_global_rect()
		var jangka_y: float = rect0.position.y if i == 0 else rect0.position.y + SAIZ_BUTANG_ATAS + SELA_BUTANG_PEMAIN + float(i - 1) * (SAIZ_BUTANG_BAWAH + SELA_BUTANG_PEMAIN)
		var saiz_jangka: float = SAIZ_BUTANG_ATAS if i == 0 else SAIZ_BUTANG_BAWAH
		if not b.is_visible_in_tree() or b.disabled:
			susun_ok = false
		if absf(r.get_center().x - rect0.get_center().x) > 0.6 or absf(r.position.y - jangka_y) > 0.6:
			susun_ok = false
		if absf(r.size.x - saiz_jangka) > 0.6 or absf(r.size.y - saiz_jangka) > 0.6:
			susun_ok = false
	_semak(susun_ok, "H1: slot atas 46x46 kekal, 6 butang bawah 38x38 (ikon visual 22 px), jarak rapat %.0f px, pusat sejajar" % SELA_BUTANG_PEMAIN)
	var lebar_skrin: float = get_viewport().get_visible_rect().size.x
	_semak(rect0.position.x > lebar_skrin * 0.5 and absf(rect0.end.x - (lebar_skrin - 12.0)) <= 0.6,
		"H1b: lajur HUD kanan berada di tepi kanan skrin (%s, lebar %.1f)" % [str(rect0), lebar_skrin])
	var inv_ada: Rect2 = btn_inv.get_global_rect()
	var kanan_ada: Rect2 = btn_kanan.get_global_rect()
	var slot1: Rect2 = btn_interaksi.get_global_rect()
	_semak(inv_ada.position.distance_to(inv_tiada.position) <= 0.6
			and kanan_ada.position.distance_to(kanan_tiada.position) <= 0.6
			and absf(inv_ada.position.y - (slot1.position.y + SAIZ_BUTANG_ATAS + SELA_BUTANG_PEMAIN)) <= 0.6,
		"H1c: ikon interaksi di slot #1 tidak menolak inventori (#2) atau butang lain")
	var kolum_susun: VBoxContainer = _hud.get("_kolum") as VBoxContainer
	_semak(kolum_susun != null and kolum_susun.get_child(0) == _hud.get("_slot_interaksi")
			and kolum_susun.get_child(1) == btn_inv,
		"H1d: slot #1 interaksi dan slot #2 inventori kekal dalam lajur")
	var kolum_rect: Rect2 = kolum_susun.get_global_rect() if kolum_susun != null else Rect2()
	var tinggi_skrin: float = get_viewport().get_visible_rect().size.y
	_semak(kolum_susun != null and absf(kolum_rect.get_center().y - tinggi_skrin * 0.5) <= 0.6,
		"H1e: blok HUD kanan duduk di tengah menegak skrin (%.2f vs %.2f)"
		% [kolum_rect.get_center().y, tinggi_skrin * 0.5])

	# --- Slot kedua Equipment + PNG lalai 5 butang filled 256x256 ---
	_semak(btn_inv.tooltip_text == "Equipment"
			and _ikon_btn(btn_inv).ends_with("btn_equipment.png"),
		"H2: slot kedua guna ikon butang Equipment (%s)" % _ikon_btn(btn_inv))
	var ikon_lima_ok: bool = true
	for pasangan in [[btn_kanan, IKON_TANGAN_KANAN], [btn_kiri, IKON_TANGAN_KIRI],
			[btn_drone, IKON_DRONE_LALAI], [btn_backpack, IKON_BACKPACK_LALAI],
			[btn_attachment, IKON_ATTACHMENT]]:
		var b: Button = pasangan[0]
		var tex: Texture2D = b.icon
		if _ikon_btn(b) != str(pasangan[1]) or tex == null \
				or tex.get_size() != Vector2(256.0, 256.0):
			ikon_lima_ok = false
	_semak(ikon_lima_ok,
		"H2b: 5 butang slot guna PNG filled 256x256 (tangan kanan/kiri, drone, backpack, attachment)")
	_semak_ikon_cyan()

	# --- Kapal sihat dekat: satu set HUD kekal, slot atas Board, kedua Ship Inventory ---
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
	await _tunggu(120)
	var board: Button = _kapal.get("_butang_board")
	var penuh_kapal: VBoxContainer = _kapal.get("_kolum_sisi") as VBoxContainer
	var rect_board: Rect2 = board.get_global_rect() if board != null else Rect2()
	var kolum: VBoxContainer = _hud.get("_kolum")
	var set_kapal_ok: bool = board != null and kolum != null and kolum.visible \
		and is_equal_approx(kolum.modulate.a, 1.0) \
		and btn_interaksi.is_visible_in_tree() and btn_interaksi.tooltip_text == "Board" \
		and _ikon_btn(btn_interaksi).ends_with("ikon_kapal_biru.png") \
		and btn_inv.is_visible_in_tree() and btn_inv.tooltip_text == "Ship Inventory" \
		and _ikon_btn(btn_inv).ends_with("ship_inventory_icon.svg") \
		and penuh_kapal != null and not penuh_kapal.is_visible_in_tree()
	for b in [btn_kanan, btn_kiri, btn_drone, btn_backpack, btn_attachment]:
		if not (b as Button).is_visible_in_tree():
			set_kapal_ok = false
	_semak(set_kapal_ok,
		"H8: kapal sihat dekat -> satu set HUD (Board + Ship Inventory + 5 slot), tiada fade, set kapal banyak tersembunyi")

	# --- Kapal jauh: slot atas ikut sasaran, tiada fade ---
	_letak_kapal(false)
	_letak_storan(true)
	await _tunggu(120)
	_semak(kolum != null and kolum.visible and is_equal_approx(kolum.modulate.a, 1.0)
			and btn_inv.is_visible_in_tree() and btn_interaksi.tooltip_text == "Storage"
			and btn_inv.tooltip_text == "Equipment",
		"H9: kapal jauh -> slot atas kembali ikon perabot, Equipment kekal, tiada fade")
	var rect_ikon: Rect2 = btn_interaksi.get_global_rect()
	_semak(absf(rect_ikon.position.x - rect_board.position.x) <= 0.6
			and rect_ikon.size.distance_to(rect_board.size) <= 0.6,
		"H10: ikon interaksi atas sebaris kanan dan sama saiz dengan ikon Board kapal (%s vs %s)"
		% [str(rect_ikon), str(rect_board)])
	# Slot atas sama saiz/tepi kanan dengan HUD kapal; 6 butang bawah lebih
	# kecil (38 px, ikon visual 22 px) tetapi jidar 8, border 2 dan radius 10
	# kekal sama.
	var kolum_ship: VBoxContainer = _kapal.find_child("ButangSisi", true, false) as VBoxContainer
	var gaya_board: StyleBoxFlat = board.get_theme_stylebox("normal") as StyleBoxFlat
	var sela_pemain: int = kolum.get_theme_constant("separation") if kolum != null else 0
	var gaya_sama: bool = kolum != null and kolum_ship != null and gaya_board != null \
		and is_equal_approx(float(sela_pemain), SELA_BUTANG_PEMAIN) \
		and absf(rect0.size.x - rect_board.size.x) <= 0.6 \
		and absf(rect0.size.y - rect_board.size.y) <= 0.6
	if gaya_sama:
		for i in senarai.size():
			if i == 0:
				continue
			var b: Button = senarai[i]
			var g: StyleBoxFlat = b.get_theme_stylebox("normal") as StyleBoxFlat
			var r: Rect2 = b.get_global_rect()
			if g == null or absf(r.size.x - SAIZ_BUTANG_BAWAH) > 0.6 \
					or absf(r.size.y - SAIZ_BUTANG_BAWAH) > 0.6:
				gaya_sama = false
				continue
			for sisi in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				if absf(g.get_content_margin(sisi) - gaya_board.get_content_margin(sisi)) > 0.1:
					gaya_sama = false
			if g.border_width_left != gaya_board.border_width_left \
					or g.corner_radius_top_left != gaya_board.corner_radius_top_left:
				gaya_sama = false
	_semak(gaya_sama,
		"H10b: slot atas 46x46 sama saiz HUD kapal; 6 butang bawah 38x38 (visual ikon 22 px, jidar 8) tetap; jarak %.0f px" % SELA_BUTANG_PEMAIN)

	# --- Kapal rosak dekat: slot atas Scrap, kedua Ship Inventory, satu set kekal ---
	_letak_storan(false)
	_kapal.set("_rosak", true)
	_letak_kapal(true)
	await _tunggu(120)
	var btn_scrap: Button = _kapal.get("_butang_scrap")
	_semak(kolum != null and kolum.visible and is_equal_approx(kolum.modulate.a, 1.0)
			and btn_interaksi.visible and btn_interaksi.tooltip_text == "Scrap"
			and _ikon_btn(btn_interaksi).ends_with("ikon_kapal_scrap_merah.png")
			and btn_inv.visible and btn_inv.tooltip_text == "Ship Inventory"
			and btn_attachment.is_visible_in_tree()
			and btn_scrap != null and not btn_scrap.is_visible_in_tree(),
		"H11: kapal rosak dekat -> slot atas Scrap, kedua Ship Inventory, 5 slot kekal, set kapal banyak tersembunyi")
	_letak_kapal(false)
	await _tunggu(120)
	_semak(kolum != null and kolum.visible and btn_interaksi.tooltip_text == "Character"
			and btn_inv.tooltip_text == "Equipment",
		"H12: kapal rosak jauh -> slot atas astronaut, Equipment kekal")

	# --- Memandu kapal: fade tukar kepada set kapal yang banyak ---
	_kapal.set("_rosak", false)
	_kapal.set("_dipandu", true)
	_kapal.call("_segarkan_butang")
	await _tunggu(320)
	_semak(kolum != null and not kolum.visible and penuh_kapal != null
			and penuh_kapal.is_visible_in_tree(),
		"H13: memandu kapal -> set kapal banyak mengambil alih HUD")
	_kapal.set("_dipandu", false)
	_kapal.call("_segarkan_butang")
	await _tunggu(320)
	_semak(kolum != null and kolum.visible and is_equal_approx(kolum.modulate.a, 1.0)
			and btn_interaksi.tooltip_text == "Character",
		"H14: berhenti memandu kapal -> HUD satu set kembali")

	# --- Perabot vs beg: satu slot ikon interaksi, paling dekat menang ---
	_beg = BEG.spawn(_dunia, _pemain.global_position + Vector2(8.0, 0.0), [
		{"id": "item_0009", "nama": "Steel", "ikon_path": "", "scene_path": "", "kuantiti": 1},
	])
	_letak_storan(false)
	_storan.global_position = _pemain.global_position + Vector2(15.0, 0.0)
	_storan.set("player_dekat", true)
	await _tunggu(140)
	var btn_beg: Button = _beg.get("_butang") if _beg != null else null
	_semak(btn_beg != null and not btn_beg.is_visible_in_tree()
			and btn_interaksi.visible and btn_interaksi.tooltip_text == "Open Bag"
			and btn_inv.tooltip_text == "Equipment",
		"H15: beg lebih dekat daripada perabot -> ikon beg di slot atas HUD (butang beg berasingan tersembunyi)")
	_beg.global_position = _pemain.global_position + Vector2(22.0, 0.0)
	await _tunggu(140)
	_semak(btn_interaksi.visible and btn_interaksi.tooltip_text == "Storage"
			and btn_beg != null and not btn_beg.is_visible_in_tree(),
		"H16: perabot lebih dekat daripada beg -> ikon perabot di slot atas, butang beg tersembunyi")
	_semak(not (btn_interaksi.visible and btn_beg != null and btn_beg.is_visible_in_tree()),
		"H17: tiada dua ikon beg/perabot kelihatan serentak")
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
	await _tunggu(140)
	_semak(_inv_ui.visible and str(_inv_ui.get("_mod")) == "pemain_equipment",
		"H24: klik butang Equipment membuka tab Character/equipment dalam panel inventory")
	_semak(not btn_inv.is_visible_in_tree(),
		"H24b: panel inventori penuh menyembunyikan HUD kanan pemain")
	btn_inv.pressed.emit()
	await _tunggu(140)
	_semak(not _inv_ui.visible and btn_inv.is_visible_in_tree(),
		"H25: klik butang Equipment lagi menutup panel; HUD kanan kembali")

	# Slot atas ikon Player/Character (tiada sasaran) mesti buka UI Player
	# Inventory mod Inventory (regresi HUD gabungan).
	btn_interaksi.pressed.emit()
	await _tunggu(140)
	_semak(_inv_ui.visible and str(_inv_ui.get("_mod")) == "pemain",
		"H25b: klik ikon Player di slot atas membuka UI Player Inventory (mod Inventory)")
	var panel_inv_ui = _inv_ui.get("_panel")
	if panel_inv_ui != null and panel_inv_ui.has_method("_on_tutup"):
		panel_inv_ui.call("_on_tutup")
	await _tunggu(140)
	_semak(not _inv_ui.visible and btn_interaksi.is_visible_in_tree(),
		"H25c: tutup panel Inventory pulihkan HUD kanan")

	var panel_expand: Control = _hud.get("_panel_expand") as Control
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
	await _tunggu(140)
	var grid_att = _hud.get("_grid_expand") as GridContainer
	var btn_une_att = _hud.get("_butang_unequip") as Button
	_semak(panel_expand != null and panel_expand.visible
			and str(_hud.get("_slot_expand")) == "attachment"
			and grid_att != null and grid_att.get_child_count() == 1
			and grid_att.get_child(0) == btn_une_att
			and btn_une_att != null and btn_une_att.disabled and btn_une_att.modulate.a < 0.8
			and panel_expand.find_children("*", "Label", true, false).is_empty()
			and not _inv_ui.visible,
		"H29: klik butang attachment buka satu petak Unequip blur/disabled tanpa label")
	btn_attachment.pressed.emit()
	await _tunggu(60)

	# Drone: butang HUD hanya buka/tutup panel expand; tekan ikon drone dalam
	# panel yang equip + aktifkan drone (tiada aktivasi berasingan).
	btn_drone.pressed.emit()
	await _tunggu(150)
	var dron_aktif: int = int(btn_drone.get("active_index"))
	_semak(dron_aktif == -1 and _ikon_btn(btn_drone) == IKON_DRONE
			and panel_expand != null and panel_expand.visible
			and str(_hud.get("_slot_expand")) == "drone",
		"H30: klik butang drone buka panel expand tanpa aktifkan drone (index=%d)" % dron_aktif)
	var grid_drone: GridContainer = _hud.get("_grid_expand") as GridContainer
	var btn_ikon_drone: Button = grid_drone.find_child("Item_drone_ringan", true, false) as Button if grid_drone != null else null
	_semak(btn_ikon_drone != null, "H30b: ikon drone equipped ada dalam panel expand")
	if btn_ikon_drone != null:
		btn_ikon_drone.pressed.emit()
		await _tunggu(150)
	var ikon_hidup = btn_drone.icon
	_semak(int(btn_drone.get("active_index")) == 0 and ikon_hidup != null
			and ikon_hidup.resource_path != IKON_DRONE
			and _ikon_btn(btn_drone) != IKON_DRONE_LALAI
			and panel_expand != null and not panel_expand.visible,
		"H31: tekan ikon drone dalam expand -> drone terus aktif, ikon glow, panel ditutup")
	btn_drone.pressed.emit()
	await _tunggu(150)
	_semak(int(btn_drone.get("active_index")) == 0 and panel_expand != null and panel_expand.visible
			and str(_hud.get("_slot_expand")) == "drone",
		"H31b: klik butang drone lagi buka expand tanpa matikan drone aktif")
	btn_ikon_drone = grid_drone.find_child("Item_drone_ringan", true, false) as Button if grid_drone != null else null
	if btn_ikon_drone != null:
		btn_ikon_drone.pressed.emit()
		await _tunggu(120)
	_semak(int(btn_drone.get("active_index")) == 0 and _ikon_btn(btn_drone) != IKON_DRONE_LALAI
			and panel_expand != null and not panel_expand.visible,
		"H31c: tekan ikon drone equipped semasa aktif -> kekal aktif, panel ditutup")
	btn_drone.call("_matikan_drone")
	await _tunggu(80)
	_semak(int(btn_drone.get("active_index")) == -1 and _ikon_btn(btn_drone) == IKON_DRONE,
		"H31d: matikan drone -> ikon drone biasa kembali")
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
