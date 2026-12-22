extends Node2D

## Ujian headless repair mod Home build:
##   1. Repair berjaya untuk Wall, Door dan Floor dalam mod Home (SP).
##   2. Tap kedua / sentuhan telefon (ScreenTouch + klik tiruan) tidak batalkan repair.
##   3. Butang Cancel biru muncul bila Repair aktif, sama saiz/gaya dengan Cancel lain,
##      batalkan plan, pulangkan Steel kerja separuh jalan dan tutup mod dengan bersih.
##   4. Laluan server MP: repair plan, tap kedua kekal, Cancel biru bersihkan dan refund.

const GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const FAIL_SERVER := [
	"user://grid_binaan.json",
	"user://pemain_inventori.json",
]
const ID_STEEL := "item_0009"
const JENIS_LANTAI := 0
const JENIS_DINDING := 1
const JENIS_PINTU := 2
const JENIS_REPAIR := 4

class AsteroidUjian extends Node2D:
	func boleh_bina_di(_pos: Vector2) -> bool:
		return true

class KesihatanPalsu extends Node:
	var is_dead: bool = false
	var hp: int = 10

var lulus: bool = true
var _inv_simpanan: Array = []
var _sandaran: Dictionary = {}

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_frame(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame

func _set_steel(q: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [{
		"id": ID_STEEL, "nama": "Steel", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": q,
	}])

func _inv_steel() -> int:
	return int(get_node("/root/InventoryManager").call("bilangan_item", ID_STEEL))

func _tengah(grid: Node2D, g: Vector2i) -> Vector2:
	return grid.to_global(grid.call("_tengah_sel", g))

func _tanda_ada(grid: Node2D, nama: String, g: Vector2i) -> bool:
	var d = grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)

func _kemajuan_ada(grid: Node2D, nama: String, g: Vector2i) -> bool:
	var d = grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)

func _buka_home(grid: Node2D) -> void:
	var rumah: Button = grid.get("_butang_rumah") as Button
	if not rumah.button_pressed:
		rumah.button_pressed = true

func _pastikan_repair(grid: Node2D) -> void:
	_buka_home(grid)
	if int(grid.get("_mod")) != JENIS_REPAIR:
		grid.call("_pilih", JENIS_REPAIR)

func _sediakan_sp() -> Dictionary:
	var akar := Node2D.new()
	akar.name = "AkarUjiRepair"
	add_child(akar)
	var asteroid := AsteroidUjian.new()
	asteroid.name = "Asteroid"
	asteroid.add_to_group("Asteroid")
	akar.add_child(asteroid)
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUji"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var hc := KesihatanPalsu.new()
	hc.name = "HealthComponent"
	pemain.add_child(hc)
	akar.add_child(pemain)
	var grid: Node2D = GRID_SCRIPT.new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await _tunggu_frame(3)
	grid.set_physics_process(false)
	grid.set_process(false)
	_set_steel(99)
	return {"root": akar, "grid": grid, "pemain": pemain}

func _uji_sp() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	var gw := Vector2i(4, 4)
	var gd := Vector2i(10, 4)
	var gf := Vector2i(16, 4)
	grid.call("muat_data_save", {"tiles": [
		{"x": gw.x, "y": gw.y, "jenis": JENIS_DINDING, "hp": 2},
		{"x": gd.x, "y": gd.y, "jenis": JENIS_PINTU, "hp": 2},
		{"x": gf.x, "y": gf.y, "jenis": JENIS_LANTAI, "hp": 1},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	# Lantai biasanya pecah terus; tetapkan HP 0 untuk uji laluan baiki lantai.
	grid.get("_hp_tile")[gf] = 0

	_buka_home(grid)
	var btn: Button = grid.get("_butang_batal_baiki") as Button
	_semak(btn != null and not btn.visible,
		"B0: butang Cancel biru tersembunyi sebelum mod Repair dipilih")
	grid.call("_pilih", JENIS_LANTAI)
	_semak(btn != null and not btn.visible,
		"B1: butang Cancel biru kekal tersembunyi untuk mod Floor")
	grid.call("_pilih", JENIS_REPAIR)
	_semak(btn != null and btn.visible
		and btn.icon == GRID_SCRIPT.IKON_HUD_BATAL_BAIKI
		and btn.size == Vector2(GRID_SCRIPT.SAIZ_PILIHAN, GRID_SCRIPT.SAIZ_PILIHAN)
		and btn.custom_minimum_size == Vector2(GRID_SCRIPT.SAIZ_PILIHAN, GRID_SCRIPT.SAIZ_PILIHAN)
		and btn.tooltip_text.contains("Cancel")
		and is_equal_approx(btn.position.x, float(GRID_SCRIPT.LANGKAH_BUTANG)),
		"B2: butang Cancel biru muncul semasa Repair, saiz dan gaya sama dengan Cancel lain")

	# --- Wall: tap kedua tidak batal; repair berjaya dekat ---
	var cw := _tengah(grid, gw)
	pemain.global_position = cw + Vector2(24.0, 0.0)
	_semak(bool(grid.call("letak", gw)) and _tanda_ada(grid, "_baiki_tanda", gw),
		"R1: mod Home Repair tanda Wall rosak")
	_semak(not bool(grid.call("letak", gw)) and _tanda_ada(grid, "_baiki_tanda", gw),
		"R2: tap kedua pada Wall tidak membatalkan plan")
	var label: Label = grid.get("_label_status") as Label
	_semak(label != null and not label.text.contains("cancelled"),
		"R3: tiada status cancel selepas tap kedua")
	grid.call("_kemas_kini_baiki", 0.5, cw)
	grid.call("_kemas_kini_baiki", 0.5, cw)
	_semak(int(grid.call("hp_tile", gw)) == 3 and not _tanda_ada(grid, "_baiki_tanda", gw),
		"R4: Wall rosak dibaiki 3/3 dalam mod Home")

	# --- Door: satu tap fizikal telefon (sentuhan + klik tiruan) kekal plan ---
	grid.call("muat_data_save", {"tiles": [
		{"x": gd.x, "y": gd.y, "jenis": JENIS_PINTU, "hp": 2},
		{"x": gf.x, "y": gf.y, "jenis": JENIS_LANTAI, "hp": 1},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	grid.get("_hp_tile")[gf] = 0
	var cd := _tengah(grid, gd)
	pemain.global_position = cd + Vector2(24.0, 0.0)
	var pos_skrin: Vector2 = get_viewport().get_canvas_transform() * cd
	var sentuh := InputEventScreenTouch.new()
	sentuh.index = 1
	sentuh.position = pos_skrin
	sentuh.pressed = true
	grid.call("_unhandled_input", sentuh)
	var klik_tiruan := InputEventMouseButton.new()
	klik_tiruan.button_index = MOUSE_BUTTON_LEFT
	klik_tiruan.position = pos_skrin
	klik_tiruan.global_position = pos_skrin
	klik_tiruan.pressed = true
	klik_tiruan.device = InputEvent.DEVICE_ID_EMULATION
	grid.call("_unhandled_input", klik_tiruan)
	var lepas := InputEventScreenTouch.new()
	lepas.index = 1
	lepas.position = pos_skrin
	lepas.pressed = false
	grid.call("_unhandled_input", lepas)
	_semak(_tanda_ada(grid, "_baiki_tanda", gd) and label != null
		and label.text.begins_with("Door marked for repair"),
		"R5: satu tap telefon kekal menanda Door tanpa cancel")
	grid.call("_kemas_kini_baiki", 0.5, cd)
	grid.call("_kemas_kini_baiki", 0.5, cd)
	_semak(int(grid.call("hp_tile", gd)) == 3 and not _tanda_ada(grid, "_baiki_tanda", gd),
		"R6: Door rosak dibaiki 3/3 dalam mod Home")

	# --- Floor: HP 0 -> 1 ---
	_pastikan_repair(grid)
	var cf := _tengah(grid, gf)
	pemain.global_position = cf + Vector2(24.0, 0.0)
	_semak(bool(grid.call("letak", gf)) and _tanda_ada(grid, "_baiki_tanda", gf),
		"R7: mod Home Repair tanda Floor rosak")
	grid.call("_kemas_kini_baiki", 0.5, cf)
	grid.call("_kemas_kini_baiki", 0.5, cf)
	_semak(int(grid.call("hp_tile", gf)) == 1 and not _tanda_ada(grid, "_baiki_tanda", gf),
		"R8: Floor rosak dibaiki 1/1 dalam mod Home")

	# --- Butang Cancel biru: kerja separuh jalan, refund Steel, reset mod ---
	var gc := Vector2i(22, 4)
	grid.call("muat_data_save", {"tiles": [
		{"x": gc.x, "y": gc.y, "jenis": JENIS_DINDING, "hp": 2},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	_pastikan_repair(grid)
	var cc := _tengah(grid, gc)
	_semak(bool(grid.call("letak", gc)) and _tanda_ada(grid, "_baiki_tanda", gc),
		"C1: plan repair Wall dibuat sebelum Cancel")
	var steel_sebelum := _inv_steel()
	grid.call("_kemas_kini_baiki", 0.2, cc)
	_semak(_kemajuan_ada(grid, "_baiki_kemajuan", gc) and _inv_steel() == steel_sebelum - 1,
		"C2: kerja repair bermula dan 1 Steel ditolak")
	btn.pressed.emit()
	_semak(not _tanda_ada(grid, "_baiki_tanda", gc)
		and not _kemajuan_ada(grid, "_baiki_kemajuan", gc),
		"C3: butang Cancel biru buang plan dan kemajuan repair")
	_semak(int(grid.call("hp_tile", gc)) == 2 and _inv_steel() == steel_sebelum,
		"C4: HP kekal 2/3 dan Steel kerja separuh jalan dipulangkan")
	_semak(int(grid.get("_mod")) == -1 and not bool(GRID_SCRIPT.mod_aktif)
		and not bool(grid.get("_buka")) and not btn.visible
		and int(grid.get("_jari")) == -1 and not bool(grid.get("_ada_hantu")),
		"C5: Cancel biru reset mod, lepas kunci sasaran dan tutup menu Home")

	# Sasaran hilang: plan repair dibuang oleh pemantau kelayakan sasaran.
	_buka_home(grid)
	grid.call("_pilih", JENIS_REPAIR)
	_semak(bool(grid.call("letak", gc)), "C6: plan repair kedua dibuat")
	grid.call("kena_serangan", gc)
	grid.call("kena_serangan", gc)
	grid.call("_kemas_kini_baiki", 0.1, cc)
	_semak(not _tanda_ada(grid, "_baiki_tanda", gc)
		and not _kemajuan_ada(grid, "_baiki_kemajuan", gc),
		"C7: sasaran musnah membuang plan repair secara automatik")
	grid.call("batal_semua_baiki")
	grid.call("tutup_mod")
	s["root"].queue_free()
	await _tunggu_frame()

func _sandaran_fail_server() -> void:
	for p in FAIL_SERVER:
		if FileAccess.file_exists(p):
			_sandaran[p] = FileAccess.get_file_as_bytes(p)
		else:
			_sandaran[p] = null

func _pulih_fail_server() -> void:
	for p in FAIL_SERVER:
		var data = _sandaran.get(p, null)
		if data == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			continue
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()

func _srv_steel(srv, email: String) -> int:
	var senarai: Array = srv.call("_konteks_inventori_email", email)
	var n := 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID_STEEL:
			n += int(e.get("kuantiti", 0))
	return n

func _uji_mp_server() -> void:
	_sandaran_fail_server()
	_set_steel(50)
	var akar := Node2D.new()
	akar.name = "DuniaUjiMPRepair"
	add_child(akar)
	var asteroid := AsteroidUjian.new()
	asteroid.name = "Asteroid"
	asteroid.add_to_group("Asteroid")
	akar.add_child(asteroid)
	var pemain := Node2D.new()
	pemain.name = "PemainMP"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	akar.add_child(pemain)
	var grid: Node2D = GRID_SCRIPT.new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await _tunggu_frame(3)
	grid.set_physics_process(false)
	grid.set_process(false)

	var srv = load("res://server/server_storage.gd").new()
	add_child(srv)
	var email := "ujirepairhome@shootingstar.test"
	var inv_awal: Array = [{
		"id": ID_STEEL, "nama": "Steel", "ikon_path": "", "scene_path": "",
		"kuantiti": 50,
	}]
	srv.set("_dunia", akar)
	srv.set("_klien", {7: {"email": email, "pos": _tengah(grid, Vector2i(9, 4)),
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	srv.set("_inventori_klien", {email: inv_awal})

	var g := Vector2i(9, 4)
	var c := _tengah(grid, g)
	grid.call("muat_data_save", {"tiles": [
		{"x": g.x, "y": g.y, "jenis": JENIS_DINDING, "hp": 2},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})

	# Server terima plan repair; tap kedua tidak membatalkan.
	srv.call("_build_tap", 7, {"jenis": JENIS_REPAIR, "x": g.x, "y": g.y})
	_semak(_tanda_ada(grid, "_baiki_tanda", g) and int(grid.get("_mod")) == -1
		and not bool(GRID_SCRIPT.mod_aktif),
		"M1: server terima plan Repair dan reset mod sementara")
	_srv_muat_inv(srv, email)
	srv.call("_build_tap", 7, {"jenis": JENIS_REPAIR, "x": g.x, "y": g.y})
	_srv_simpan_inv(srv, email)
	_semak(_tanda_ada(grid, "_baiki_tanda", g),
		"M2: tap kedua repair di server tidak membatalkan plan")

	# Kerja separuh jalan ditolak Steel, kemudian Cancel biru pulangkan.
	srv.call("_grid_sediakan_inventori", email)
	grid.call("_kemas_kini_baiki", 0.2, c + Vector2(24.0, 0.0))
	_semak(_kemajuan_ada(grid, "_baiki_kemajuan", g) and _inv_steel() == 49,
		"M3: server mula kerja repair dan tolak 1 Steel")
	_srv_simpan_inv(srv, email)
	srv.call("_build_cancel_baiki", 7)
	_semak(not _tanda_ada(grid, "_baiki_tanda", g)
		and not _kemajuan_ada(grid, "_baiki_kemajuan", g),
		"M4: Cancel repair server buang plan dan kemajuan")
	_semak(_srv_steel(srv, email) == 50 and int(grid.call("hp_tile", g)) == 2,
		"M5: server pulangkan 1 Steel dan HP kekal 2/3 selepas Cancel")
	_semak(int(grid.get("_mod")) == -1 and not bool(GRID_SCRIPT.mod_aktif),
		"M6: Cancel repair server menutup mod dengan bersih")
	_semak(bool(srv.call("_mesej_bina_disekat_kapal", "build_cancel_baiki")),
		"M7: server sekat Cancel repair Home bila pemain dalam kapal")

	srv.queue_free()
	akar.queue_free()
	await _tunggu_frame()
	_pulih_fail_server()

func _srv_muat_inv(srv, email: String) -> void:
	srv.call("_grid_sediakan_inventori", email)

func _srv_simpan_inv(srv, email: String) -> void:
	var inv := get_node("/root/InventoryManager")
	var senarai = inv.get("senarai_barang")
	srv.set("_inventori_klien", {email: (senarai as Array).duplicate(true) if typeof(senarai) == TYPE_ARRAY else []})
	inv.set("_memulihkan", false)

func _jalan() -> void:
	await _tunggu_frame()
	var inv := get_node("/root/InventoryManager")
	_inv_simpanan = (inv.get("senarai_barang") as Array).duplicate(true)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	await _uji_sp()
	await _uji_mp_server()
	inv.set("senarai_barang", _inv_simpanan)
	inv.set("_memulihkan", false)
	print("LULUS=", lulus)
	await _tunggu_frame()
	get_tree().quit(0 if lulus else 1)
