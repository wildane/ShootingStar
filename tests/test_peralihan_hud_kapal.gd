extends Node2D

## Ujian regresi HUD kanan satu set dan fade set kapal banyak:
## SP: default, MP: -- --mod=mp.
## - Jauh dari kapal: slot atas ikon astronaut, slot kedua Equipment.
## - Dekat kapal sihat/rosak: SATU set kekal (tanpa fade). Slot atas jadi
##   Board/Scrap, slot kedua jadi Ship Inventory, 5 slot bawah kekal.
## - Naik kapal (tekan Board): fade antara HUD satu set dan set kapal banyak
##   (Exit, Ship Inventory, senjata, status). Tiada saat dua-dua set penuh.
## - Keluar kapal: fade kembali ke HUD satu set, kemudian dekat kapal kekal
##   paparan Board/Ship Inventory tanpa fade.
## - Jauh semula: slot atas kembali astronaut tanpa fade.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

var lulus: bool = true
var mp_mode: bool = false
var _dunia: Node2D = null
var _pemain: CharacterBody2D = null
var _hud: CanvasLayer = null
var _kapal: Node2D = null
var _rect_atas_pemain: Rect2 = Rect2()
var _rect_atas_kapal: Rect2 = Rect2()
var _rect_kapal_direkod: bool = false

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

func _buat_pemain(nama: String, pos: Vector2, tempatan: bool) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = nama
	p.add_to_group("Player")
	p.set_meta("local", tempatan)
	if not tempatan:
		p.set_meta("dari_server", true)
	_dunia.add_child(p)
	p.global_position = pos
	p.set_physics_process(false)
	p.set_process(false)
	return p

func _kolum_pemain() -> VBoxContainer:
	return _hud.get("_kolum") as VBoxContainer

func _kolum_kapal() -> VBoxContainer:
	var k = _kapal.get("_kolum_sisi")
	if k is VBoxContainer:
		return k as VBoxContainer
	return _kapal.find_child("ButangSisi", true, false) as VBoxContainer

func _alpha_pemain() -> float:
	var k: VBoxContainer = _kolum_pemain()
	if k == null or not is_instance_valid(k) or not k.visible:
		return 0.0
	return k.modulate.a

func _alpha_kapal() -> float:
	var k: VBoxContainer = _kolum_kapal()
	if k == null or not is_instance_valid(k) or not k.visible:
		return 0.0
	return k.modulate.a

func _kapal_ada_hud() -> bool:
	var k: VBoxContainer = _kolum_kapal()
	if k == null or not is_instance_valid(k) or not k.is_visible_in_tree() or k.modulate.a <= 0.001:
		return false
	for nama in ["_butang_board", "_butang_scrap", "_butang_inventori", "_butang_railgun"]:
		var b = _kapal.get(nama)
		if b is Button and (b as Button).visible:
			return true
	return false

func _butang_atas() -> Button:
	return _hud.get("_butang") as Button

func _butang_kedua() -> Button:
	return _hud.get("_butang_inventori") as Button

func _ikon_btn(b) -> String:
	if b == null or not is_instance_valid(b):
		return ""
	var ikon = b.icon
	return ikon.resource_path if ikon is Texture2D else ""

func _semak_satu_set(label: String, jangka_atas: String) -> void:
	var kp: VBoxContainer = _kolum_pemain()
	var atas: Button = _butang_atas()
	var kedua: Button = _butang_kedua()
	var ap: float = _alpha_pemain()
	var ak: float = _alpha_kapal()
	var ok: bool = kp != null and kp.is_visible_in_tree() and ap >= 0.999 \
		and ak <= 0.001 and not _kapal_ada_hud()
	if jangka_atas == "Board":
		ok = ok and atas != null and atas.is_visible_in_tree() and atas.tooltip_text == "Board" \
			and _ikon_btn(atas).ends_with("ikon_kapal_biru.png") \
			and kedua != null and kedua.is_visible_in_tree() and kedua.tooltip_text == "Ship Inventory" \
			and _ikon_btn(kedua).ends_with("ship_inventory_icon.svg")
	elif jangka_atas == "Scrap":
		ok = ok and atas != null and atas.is_visible_in_tree() and atas.tooltip_text == "Scrap" \
			and _ikon_btn(atas).ends_with("ikon_kapal_scrap_merah.png") \
			and kedua != null and kedua.is_visible_in_tree() and kedua.tooltip_text == "Ship Inventory" \
			and _ikon_btn(kedua).ends_with("ship_inventory_icon.svg")
	else:
		ok = ok and atas != null and atas.is_visible_in_tree() and atas.tooltip_text == "Character" \
			and _ikon_btn(atas).ends_with("ikon_pemain_biru.png") \
			and kedua != null and kedua.is_visible_in_tree() and kedua.tooltip_text == "Equipment" \
			and _ikon_btn(kedua).ends_with("btn_equipment.png")
	_semak(ok, "%s: satu set HUD kelihatan (slot atas %s, kedua %s), set kapal banyak tersembunyi (p=%.2f k=%.2f)"
		% [label, jangka_atas, "Ship Inventory" if jangka_atas != "Character" else "Equipment", ap, ak])
	if kp != null and kp.is_visible_in_tree():
		for nama in ["_butang_tangan_kanan", "_butang_tangan_kiri", "_butang_drone",
				"_butang_backpack", "_butang_attachment"]:
			var b = _hud.get(nama)
			if not (b is Button and (b as Button).is_visible_in_tree()):
				_semak(false, "%s: 5 slot bawah mesti kekal kelihatan" % label)
				break
	var r: Rect2 = atas.get_global_rect()
	if _rect_atas_pemain.size.x <= 0.0:
		_rect_atas_pemain = r
	else:
		_semak(r.position.distance_to(_rect_atas_pemain.position) <= 0.6 \
				and r.size.distance_to(_rect_atas_pemain.size) <= 0.6,
			label + ": butang slot atas HUD tidak berganjak")

## Periksa peralihan fade: alpha kedua-dua set berubah beransur dan tidak
## pernah kedua-duanya penuh serentak.
func _sampel_peralihan(label: String) -> void:
	var n_pemain_antara: int = 0
	var n_kapal_antara: int = 0
	var dua_penuh: bool = false
	var alpha_sah: bool = true
	var mula := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mula < 400:
		await get_tree().process_frame
		var ap: float = _alpha_pemain()
		var ak: float = _alpha_kapal()
		if ap < -0.001 or ap > 1.001 or ak < -0.001 or ak > 1.001:
			alpha_sah = false
		if ap > 0.95 and ak > 0.95:
			dua_penuh = true
		if ap > 0.02 and ap < 0.98:
			n_pemain_antara += 1
		if ak > 0.02 and ak < 0.98:
			n_kapal_antara += 1
	_semak(alpha_sah, label + ": alpha kedua-dua set kekal dalam julat 0..1")
	_semak(n_pemain_antara > 0 and n_kapal_antara > 0,
		label + ": alpha set pemain dan set kapal berubah beransur (sampel %d/%d)"
		% [n_pemain_antara, n_kapal_antara])
	_semak(not dua_penuh, label + ": tiada saat dua-dua set penuh kelihatan serentak")

func _semak_tiada_fade(label: String) -> void:
	var antara_p: bool = false
	var antara_k: bool = false
	var mula := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mula < 140:
		await get_tree().process_frame
		var ap: float = _alpha_pemain()
		var ak: float = _alpha_kapal()
		if ap > 0.02 and ap < 0.98:
			antara_p = true
		if ak > 0.02 and ak < 0.98:
			antara_k = true
	_semak(not antara_p and not antara_k and is_equal_approx(_alpha_pemain(), 1.0)
			and _alpha_kapal() <= 0.001,
		label + ": tiada fade bila jarak kapal berubah (p=%.2f k=%.2f)"
		% [_alpha_pemain(), _alpha_kapal()])

func _semak_kapal_banyak(label: String, jangka: String) -> void:
	var ap: float = _alpha_pemain()
	var ak: float = _alpha_kapal()
	var board: Button = _kapal.get("_butang_board")
	var scrap: Button = _kapal.get("_butang_scrap")
	var inv: Button = _kapal.get("_butang_inventori")
	var rail: Button = _kapal.get("_butang_railgun")
	var kp: VBoxContainer = _kolum_pemain()
	var bt: Button = board if jangka == "exit" else scrap
	var set_ok: bool = bt != null and bt.is_visible_in_tree() and ak >= 0.999 \
		and ap <= 0.001 and kp != null and not kp.is_visible_in_tree()
	if jangka == "exit":
		set_ok = set_ok and board.tooltip_text == "Exit" \
			and inv != null and inv.is_visible_in_tree() \
			and rail != null and rail.is_visible_in_tree() \
			and scrap != null and not scrap.visible
	else:
		set_ok = set_ok and scrap.tooltip_text == "Scrap" \
			and board != null and not board.is_visible_in_tree()
	_semak(set_ok, label + ": set kapal banyak (%s) kelihatan penuh, HUD satu set tersembunyi (p=%.2f k=%.2f)"
		% [jangka, ap, ak])
	if bt != null and bt.is_visible_in_tree():
		if not _rect_kapal_direkod:
			_rect_atas_kapal = bt.get_global_rect()
			_rect_kapal_direkod = true
		var r: Rect2 = bt.get_global_rect()
		_semak(r.position.distance_to(_rect_atas_kapal.position) <= 0.6 \
				and r.size.distance_to(_rect_atas_kapal.size) <= 0.6,
			label + ": butang HUD kapal tidak berganjak")

func _jalan() -> void:
	NetworkManager.aktif = mp_mode
	_dunia = Node2D.new()
	_dunia.name = "DuniaUji"
	add_child(_dunia)
	_pemain = _buat_pemain("PemainUjian", Vector2.ZERO, true)
	if mp_mode:
		_buat_pemain("PemainJauh", Vector2(900.0, 900.0), false)
	await get_tree().process_frame

	_hud = IKON.new()
	_hud.name = "IkonInteraksi"
	_dunia.add_child(_hud)
	_kapal = SHIP.instantiate()
	_kapal.name = "KapalUjian"
	_dunia.add_child(_kapal)
	await get_tree().process_frame
	_kapal.set_physics_process(false)
	_kapal.global_position = Vector2(6000.0, 6000.0)
	_kapal.call("_segarkan_butang")
	await _tunggu(120)
	_semak_satu_set("A0", "Character")
	var board_kapal: Button = _kapal.get("_butang_board") as Button
	var rect_pemain: Rect2 = _butang_atas().get_global_rect()
	var rect_kapal: Rect2 = board_kapal.get_global_rect() if board_kapal != null else Rect2()
	_semak(board_kapal != null and absf(rect_pemain.position.x - rect_kapal.position.x) <= 0.6
			and rect_pemain.size.distance_to(rect_kapal.size) <= 0.6,
		"A0b: saiz dan tepi kanan slot atas HUD satu set sama dengan slot atas set kapal")

	# 1) Kapal sihat dekat: tiada fade, slot atas Board, kedua Ship Inventory.
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _tunggu(80)
	await _semak_tiada_fade("K1")
	_semak_satu_set("K1", "Board")

	# 2) Kapal dijauhkan: tiada fade, slot atas kembali astronaut.
	_pemain.global_position = Vector2.ZERO
	await _tunggu(80)
	await _semak_tiada_fade("K2")
	_semak_satu_set("K2", "Character")

	# 3) Kapal rosak dekat: tiada fade, slot atas Scrap, kedua Ship Inventory.
	_kapal.call("take_damage", 9999.0)
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _tunggu(80)
	await _semak_tiada_fade("K3")
	_semak_satu_set("K3", "Scrap")

	# 4) Jauh semula: slot atas astronaut.
	_kapal.call("_pulihkan_penuh")
	_pemain.global_position = Vector2.ZERO
	await _tunggu(80)
	await _semak_tiada_fade("K4")
	_semak_satu_set("K4", "Character")

	# 5) Dekat kapal kemudian tekan Board: fade tukar kepada set kapal banyak.
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _tunggu(80)
	_semak_satu_set("K5", "Board")
	_kapal.call("_togol_board")
	await _sampel_peralihan("K5b")
	await _tunggu(650)
	var di_pandu: bool = bool(_kapal.get("_dipandu"))
	_semak(di_pandu and _kapal_ada_hud() and _alpha_pemain() <= 0.001,
		"K6: sedang memandu -> set kapal banyak kelihatan, HUD satu set tersembunyi (p=%.2f k=%.2f)"
		% [_alpha_pemain(), _alpha_kapal()])
	if di_pandu:
		_semak_kapal_banyak("K6", "exit")

	# 6) Exit: fade kembali ke HUD satu set; dekat kapal kekal Board/Ship Inventory.
	_kapal.call("_togol_board")
	await _sampel_peralihan("K7")
	await _tunggu(650)
	_semak(not bool(_kapal.get("_dipandu")) and not _pemain.is_in_group("DalamKapal"),
		"K7: pemain sudah keluar kapal")
	_semak_satu_set("K7", "Board")
	await _semak_tiada_fade("K7b")

	# 7) Selepas Exit, pemain bergerak jauh: tiada fade, slot atas astronaut.
	_pemain.global_position = Vector2.ZERO
	await _tunggu(80)
	await _semak_tiada_fade("K8")
	_semak_satu_set("K8", "Character")

	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
