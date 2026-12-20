extends Node2D

## Ujian regresi kedudukan & hayat popup dunia "+N <item>" (SP dan MP).
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/popup_mp, layout@shootingstar.test)

const IKON_STEEL := preload("res://scene/Item/0009Steel/Image_steel.png")
const ITEM_STEEL := {
	"id": "item_0009", "nama": "Steel",
	"ikon_path": "res://scene/Item/0009Steel/Image_steel.png",
	"scene_path": "res://scene/Item/0009Steel/Steel.tscn",
	"jumlah": 1,
}

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init: bool = false
var _level: Node = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _tunggu_sehingga(ms: int, syarat: Callable) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if bool(syarat.call()):
			return true
		await get_tree().process_frame
	return bool(syarat.call())

func _on_init(_d) -> void:
	_init = true

func _popup_dengan_teks(teks: String, induk_nama: String = "") -> Control:
	for nod in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		if induk_nama != "" and str(nod.get_parent().name) != induk_nama:
			continue
		for anak in nod.get_children():
			if anak is Label and (anak as Label).text == teks:
				return nod as Control
	return null

func _kanvas_level(level: Node) -> CanvasLayer:
	var c := level.find_child("CanvasLayer", true, false)
	return c as CanvasLayer

func _pos_layar_jangka(level: Node, pos_dunia: Vector2, lebar: float, naik: float = 0.0) -> Vector2:
	var vp: Viewport = level.get_viewport()
	return vp.get_canvas_transform() * pos_dunia + Vector2(-lebar * 0.5, -14.0 - naik)

func _pemain_lokal() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
			return p as Node2D
	return null

func _scripts_tidak_tersangkut(awalan: String) -> void:
	var terlihat := false
	var pos_buruk := ""
	for n in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if not is_instance_valid(n) or not (n is CanvasItem) or not (n is Control):
			continue
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		for anak in c.get_children():
			if anak is Label:
				var t := (anak as Label).text
				if t == "+1 Steel" or t == "-1 Steel":
					terlihat = true
					pos_buruk = str(c.global_position)
	_semak(not terlihat, "%s: tiada popup Steel tersangkut/dipaparkan semula di bucu (%s)" % [awalan, pos_buruk])

func _uji_popup_dinamik(level: Node, pemain: Node2D, awalan: String) -> void:
	var cam := pemain.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 3500
		cam.limit_right = 4800
		cam.limit_top = 3500
		cam.limit_bottom = 4800
	# Pemain di tepi kiri atas skrin (kamera clamp sempadan dunia).
	pemain.global_position = Vector2(3556.0, 3540.0)
	await _tunggu(350)
	var pos_anchor: Vector2 = pemain.global_position + Vector2(0.0, 0.0)
	var teks := "+1 Steel %s" % awalan
	DropComponent.tunjuk_popup_terapung(IKON_STEEL, teks, pos_anchor, level)
	var popup := _popup_dengan_teks(teks)
	_semak(popup != null and str(popup.get_parent().name) == "CanvasLayer",
		"%s1: popup dunia dicipta dalam CanvasLayer" % awalan)
	if popup == null:
		return
	var pos0 := popup.global_position
	var vp: Viewport = level.get_viewport()
	var skrin := Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	_semak(skrin.has_point(pos0 + popup.size * 0.5) or skrin.intersects(Rect2(pos0, popup.size)),
		"%s2: popup muncul dekat objek di tepi skrin, bukan tersangkut bucu (pos %s)" % [awalan, str(pos0)])
	await _tunggu(180)
	var pos1 := popup.global_position
	_semak(pos1.y < pos0.y - 0.5, "%s3: popup naik sedikit (%.1f -> %.1f)" % [awalan, pos0.y, pos1.y])
	_semak(absf(pos1.x - pos0.x) <= 1.0, "%s4: popup kekal atas paksi mendatar objek" % awalan)
	# Kamera bergerak: popup mesti ikut posisi dunia yang sama.
	var anchor_tetap := pos_anchor
	pemain.global_position = Vector2(3680.0, 3540.0)
	await _tunggu(350)
	var pos2 := popup.global_position
	var jangka2 := _pos_layar_jangka(level, anchor_tetap, popup.size.x)
	_semak(absf(pos2.x - jangka2.x) <= 2.0 and absf(pos2.x - pos1.x) > 15.0,
		"%s5: popup ikut kamera bergerak (pos %.1f,%.1f -> %.1f,%.1f)" % [awalan, pos1.x, pos1.y, pos2.x, pos2.y])
	# Objek keluar pandangan kamera: popup tidak boleh clamp/lekat di bucu.
	pemain.global_position = Vector2(3800.0, 3540.0)
	await _tunggu(250)
	var di_luar := not Rect2(popup.global_position, popup.size).intersects(skrin)
	_semak(di_luar,
		"%s6: objek keluar skrin -> popup bergerak keluar, tiada clamp bucu (pos %s)" % [awalan, str(popup.global_position)])
	# Tunggu cukup lama melebihi hayat popup: node mesti dibuang dan tak kembali.
	await _tunggu(450)
	var hilang: bool = not is_instance_valid(popup)
	_semak(hilang and _popup_dengan_teks(teks) == null,
		"%s7: popup dibuang dari scene selepas tamat dan tiada dalam kumpulan" % awalan)
	_scripts_tidak_tersangkut(awalan + "8")

func _uji_iklan_buildgrid(level: Node, pemain: Node2D, awalan: String) -> void:
	var bg = level.get_node_or_null("BuildGrid")
	if bg == null:
		_semak(false, "%sBG: BuildGrid tiada" % awalan)
		return
	var cam := pemain.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 3500
		cam.limit_right = 4800
		cam.limit_top = 3500
		cam.limit_bottom = 4800
	pemain.global_position = Vector2(4330.0, 4330.0)
	await _tunggu(300)
	bg.call("_apung_keluli", 1)
	await _tunggu(40)
	var baris: Control = _popup_dengan_teks("+1 Steel", "HudBinaGridTerapung")
	_semak(baris != null and baris.is_visible_in_tree()
		and baris.global_position.distance_to(Vector2.ZERO) > 20.0,
		"%sBG1: iklan +1 Steel BuildGrid muncul dekat pemain, bukan di (0,0)" % awalan)
	await _tunggu(800)
	var masih_aktif: bool = baris != null and is_instance_valid(baris) \
		and baris.is_visible_in_tree()
	_semak(not masih_aktif and _popup_dengan_teks("+1 Steel", "HudBinaGridTerapung") == null,
		"%sBG2: iklan BuildGrid tamat, tersembunyi dan tidak dipaparkan semula" % awalan)
	# Buka/tutup panel UI tidak boleh menghidupkan semula iklan yang sudah tamat.
	for ui in get_tree().get_nodes_in_group("UI_Dunia"):
		if ui is PlayerInventoryUI:
			ui.call("show_inventory")
			await _tunggu(50)
			ui.visible = false
			await _tunggu(50)
	_semak(not masih_aktif and _popup_dengan_teks("+1 Steel", "HudBinaGridTerapung") == null,
		"%sBG3: buka/tutup panel UI tidak memaparkan semula iklan Steel" % awalan)
	_scripts_tidak_tersangkut(awalan + "BG4")

func _uji_sp() -> void:
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1300)
	_scripts_tidak_tersangkut("SP0: selepas level dimuat")
	var pemain := _pemain_lokal()
	_semak(pemain != null, "SP: pemain lokal wujud")
	if pemain == null:
		return
	await _uji_popup_dinamik(_level, pemain, "SP")
	await _uji_iklan_buildgrid(_level, pemain, "SP")

func _uji_mp() -> void:
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "PopKedudukan")
	if not await _tunggu_sehingga(8000, func(): return _init):
		_semak(false, "MP0: klien bersambung ke server ujian 8899")
		return
	get_window().size = Vector2i(280, 480)
	NetworkManager.aktif = true
	seed(NetworkManager.seed_dunia)
	_level = load("res://scene/level_3/level_3.tscn").instantiate()
	add_child(_level)
	await _tunggu(1300)
	_scripts_tidak_tersangkut("MP0: selepas level MP dimuat")
	var pemain := _pemain_lokal()
	_semak(pemain != null, "MP: pemain lokal wujud")
	if pemain == null:
		return
	var mw = _level.get_node_or_null("MultiplayerWorld")
	_semak(mw != null, "MP1: MultiplayerWorld wujud")
	if mw == null:
		return
	# Ramai pemain: pemain lain diletak lebih awal dalam kumpulan Player.
	for i in 3:
		var lain := CharacterBody2D.new()
		lain.name = "PemainJauh%d" % i
		lain.add_to_group("Player")
		lain.set_meta("local", false)
		_level.add_child(lain)
		lain.global_position = Vector2(4500.0 + float(i) * 40.0, 4500.0)
	await _tunggu(80)
	# Drop popup daripada mesej server dengan x/y objek sebenar.
	var cam := pemain.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 3500
		cam.limit_right = 4800
		cam.limit_top = 3500
		cam.limit_bottom = 4800
	pemain.global_position = Vector2(3556.0, 3540.0)
	await _tunggu(350)
	var pos_obj: Vector2 = pemain.global_position
	var teks := "+1 Steel"
	var data := {"item": ITEM_STEEL, "jumlah": 1,
		"x": pos_obj.x, "y": pos_obj.y, "id": 123456}
	mw.call("_on_drop_update", data)
	var popup := _popup_dengan_teks(teks, "CanvasLayer")
	_semak(popup != null and popup.global_position.distance_to(_pos_layar_jangka(_level, pos_obj, popup.size.x)) <= 2.0,
		"MP2: popup drop server guna posisi dunia objek (x/y), bukan (0,0)")
	if popup == null:
		return
	var pos0 := popup.global_position
	await _tunggu(180)
	_semak(popup.global_position.y < pos0.y - 0.5, "MP3: popup MP naik sedikit")
	pemain.global_position = Vector2(3680.0, 3540.0)
	await _tunggu(350)
	var jangka := _pos_layar_jangka(_level, pos_obj, popup.size.x)
	_semak(absf(popup.global_position.x - jangka.x) <= 2.0,
		"MP4: popup MP ikut kamera bergerak")
	pemain.global_position = Vector2(3800.0, 3540.0)
	await _tunggu(250)
	var vp: Viewport = _level.get_viewport()
	var skrin := Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	_semak(not Rect2(popup.global_position, popup.size).intersects(skrin),
		"MP5: objek keluar skrin -> popup MP keluar, tiada clamp bucu")
	await _tunggu(450)
	var hilang: bool = not is_instance_valid(popup)
	_semak(hilang and _popup_dengan_teks(teks, "CanvasLayer") == null,
		"MP6: popup MP dibuang dari scene selepas tamat")
	# Mesej lama tanpa x/y dan objek tidak wujud: tiada popup di (0,0).
	var mw2 = mw
	var dummy := {"item": ITEM_STEEL, "jumlah": 1, "id": 987654}
	# Teks berbeza tidak boleh dihasilkan; cukup sahkan tiada popup baharu di (0,0).
	mw2.call("_on_drop_update", dummy)
	await _tunggu(80)
	var ada_popup_baharu := false
	for n in get_tree().get_nodes_in_group(LapisanPanelUI.GRUP_POPUP):
		if is_instance_valid(n) and n is Control and (n as Control).is_visible_in_tree() \
				and (n as Control).global_position.distance_to(Vector2.ZERO) < 15.0:
			for anak in n.get_children():
				if anak is Label and str((anak as Label).text).begins_with("+1 Steel"):
					ada_popup_baharu = true
	_semak(not ada_popup_baharu,
		"MP7: mesej drop tanpa posisi tidak hasilkan popup tersangkut di bucu")
	await _uji_iklan_buildgrid(_level, pemain, "MP")
	NetworkManager.putuskan()
	_level.queue_free()
	await _tunggu(40)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
