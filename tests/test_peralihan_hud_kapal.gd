extends Node2D

## Ujian regresi peralihan smooth set HUD kanan pemain <-> set HUD kapal
## (SP: default, MP: -- --mod=mp):
## - Kiraan alpha ditengah peralihan (0..1) untuk kedua-dua set.
## - Tiada saat kedua-dua set penuh kelihatan serentak.
## - Keadaan akhir betul: hanya satu set kelihatan, butang ikut keadaan.
## - Kedudukan butang tidak berubah semasa/sesudah peralihan.
## - Kes: kapal sihat dekat, kapal rosak dekat, memandu, selepas exit, jauh.

const IKON := preload("res://scene/ui/IkonInteraksi.gd")
const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")

var lulus: bool = true
var mp_mode: bool = false
var _dunia: Node2D = null
var _pemain: CharacterBody2D = null
var _hud: CanvasLayer = null
var _kapal: Node2D = null
var _rect_inv_pemain: Rect2 = Rect2()
var _rect_board_kapal: Rect2 = Rect2()
var _rect_board_direkod: bool = false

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
	if k == null or not is_instance_valid(k) or k.modulate.a <= 0.001:
		return false
	for nama in ["_butang_board", "_butang_scrap", "_butang_inventori", "_butang_railgun"]:
		var b = _kapal.get(nama)
		if b is Button and (b as Button).visible:
			return true
	return false

## Periksa peralihan sedang berjalan: alpha kedua-dua set berubah secara
## beransur dan tidak pernah kedua-duanya penuh serentak.
func _sampel_peralihan(label: String) -> void:
	var n_pemain_antara: int = 0
	var n_kapal_antara: int = 0
	var dua_penuh: bool = false
	var alpha_sah: bool = true
	var mula := Time.get_ticks_msec()
	while Time.get_ticks_msec() - mula < 450:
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

func _semak_akhir_pemain(label: String) -> void:
	var kp: VBoxContainer = _kolum_pemain()
	var btn_inv: Button = _hud.get("_butang_inventori")
	var ap: float = _alpha_pemain()
	var ak: float = _alpha_kapal()
	_semak(ap >= 0.999 and ak <= 0.001 and kp != null and kp.visible \
			and btn_inv != null and btn_inv.is_visible_in_tree() and not _kapal_ada_hud(),
		label + ": set pemain kelihatan penuh, set kapal tersembunyi (p=%.2f k=%.2f)"
		% [ap, ak])
	if kp != null and btn_inv != null and btn_inv.is_visible_in_tree():
		var r: Rect2 = btn_inv.get_global_rect()
		_semak(r.position.distance_to(_rect_inv_pemain.position) <= 0.6 \
				and r.size.distance_to(_rect_inv_pemain.size) <= 0.6,
			label + ": kedudukan butang HUD pemain tidak berganjak")

func _semak_akhir_kapal(label: String, jangka: String) -> void:
	var ap: float = _alpha_pemain()
	var ak: float = _alpha_kapal()
	var board: Button = _kapal.get("_butang_board")
	var scrap: Button = _kapal.get("_butang_scrap")
	var inv: Button = _kapal.get("_butang_inventori")
	var rail: Button = _kapal.get("_butang_railgun")
	var kp: VBoxContainer = _kolum_pemain()
	var bt: Button = null
	if jangka == "board":
		bt = board
	elif jangka == "scrap":
		bt = scrap
	elif jangka == "exit":
		bt = board
	var set_ok: bool = bt != null and bt.is_visible_in_tree() and ak >= 0.999 \
		and ap <= 0.001 and kp != null and not kp.is_visible_in_tree()
	if jangka == "board":
		set_ok = set_ok and board.tooltip_text == "Board" \
			and inv != null and inv.is_visible_in_tree() and scrap != null and not scrap.visible
	elif jangka == "scrap":
		set_ok = set_ok and scrap.tooltip_text == "Scrap" \
			and board != null and not board.visible
	elif jangka == "exit":
		set_ok = set_ok and board.tooltip_text == "Exit" \
			and inv != null and inv.is_visible_in_tree() \
			and rail != null and rail.is_visible_in_tree()
	_semak(set_ok, label + ": set kapal (%s) kelihatan penuh, set pemain tersembunyi (p=%.2f k=%.2f)"
		% [jangka, ap, ak])
	if bt != null and bt.is_visible_in_tree():
		if not _rect_board_direkod:
			_rect_board_kapal = bt.get_global_rect()
			_rect_board_direkod = true
		var r: Rect2 = bt.get_global_rect()
		_semak(r.position.distance_to(_rect_board_kapal.position) <= 0.6 \
				and r.size.distance_to(_rect_board_kapal.size) <= 0.6,
			label + ": kedudukan butang HUD kapal tidak berganjak")

func _jenis_kolum_pemain() -> void:
	var kp: VBoxContainer = _kolum_pemain()
	var btn_inv: Button = _hud.get("_butang_inventori")
	var ap: float = _alpha_pemain()
	var ak: float = _alpha_kapal()
	var ok: bool = kp != null and kp.visible and ap >= 0.999 and ak <= 0.001 \
		and btn_inv != null and btn_inv.is_visible_in_tree() and not _kapal_ada_hud()
	_semak(ok, "A0: keadaan awal jauh dari kapal -> set pemain kelihatan, set kapal tersembunyi (p=%.2f k=%.2f)"
		% [ap, ak])
	if btn_inv != null:
		_rect_inv_pemain = btn_inv.get_global_rect()

func _jalan() -> void:
	NetworkManager.aktif = mp_mode
	_dunia = Node2D.new()
	_dunia.name = "DuniaUji"
	add_child(_dunia)
	_pemain = _buat_pemain("PemainUjian", Vector2.ZERO, true)
	if mp_mode:
		# Pemain jauh (MP) tidak boleh mempengaruhi set HUD pemain tempatan.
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
	await _tunggu(320)
	_jenis_kolum_pemain()

	# 1) Kapal sihat dekat: set pemain pudar keluar, set kapal (Board) pudar masuk.
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _sampel_peralihan("K1")
	await _tunggu(30)
	_semak_akhir_kapal("K1", "board")

	# 2) Kapal dijauhkan: set kapal pudar keluar, set pemain pudar masuk.
	_pemain.global_position = Vector2.ZERO
	await _sampel_peralihan("K2")
	await _tunggu(30)
	_semak_akhir_pemain("K2")

	# 3) Kapal rosak dekat: set kapal (Scrap) pudar masuk.
	# Guna take_damage supaya baki despawn SP ditetapkan (bukan 0).
	_kapal.call("take_damage", 9999.0)
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _sampel_peralihan("K3")
	await _tunggu(30)
	_semak_akhir_kapal("K3", "scrap")

	# 4) Jauh semula: set pemain kembali.
	_kapal.call("_pulihkan_penuh")
	_pemain.global_position = Vector2.ZERO
	await _sampel_peralihan("K4")
	await _tunggu(30)
	_semak_akhir_pemain("K4")

	# 5) Memandu kapal: set kapal (Exit) kekal satu-satunya set kelihatan.
	_pemain.global_position = _kapal.global_position + Vector2(20.0, 0.0)
	await _sampel_peralihan("K5")
	await _tunggu(30)
	_semak_akhir_kapal("K5", "board")
	_kapal.call("_togol_board")
	await _tunggu(700)
	var di_pandu: bool = bool(_kapal.get("_dipandu"))
	_semak(di_pandu and _kapal_ada_hud() and _alpha_pemain() <= 0.001,
		"K6: sedang memandu -> set kapal kelihatan, set pemain tersembunyi (p=%.2f k=%.2f)"
		% [_alpha_pemain(), _alpha_kapal()])
	if di_pandu:
		_semak_akhir_kapal("K6", "exit")

	# 6) Selepas Exit: pemain dekat kapal -> set kapal (Board) kekal kelihatan.
	_kapal.call("_togol_board")
	await _tunggu(700)
	_semak(not bool(_kapal.get("_dipandu")) and not _pemain.is_in_group("DalamKapal"),
		"K7: pemain sudah keluar kapal")
	_semak_akhir_kapal("K7", "board")

	# 7) Selepas Exit, pemain bergerak jauh: set pemain pudar masuk semula.
	_pemain.global_position = Vector2.ZERO
	await _sampel_peralihan("K8")
	await _tunggu(30)
	_semak_akhir_pemain("K8")

	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	get_tree().quit(0 if lulus else 1)
