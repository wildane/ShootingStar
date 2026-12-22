extends Node2D

## Ujian headless tiga pembetulan:
## 1. Repair berjaya pada jarak berdiri dekat sasaran (JARAK_REPAIR 28 px) dan
##    tap kedua tidak lagi membatalkan repair; butang Cancel biru yang reset mod.
## 2. Mod Home build dan build perabot terkunci bila pemain dalam kapal (SP),
##    server MP menolak permintaan build Home, dan pulih bila turun kapal.
## 3. Nama dan email menu Multiplayer kekal selepas menu ditutup dan dibuka
##    semula; hanya sambungan berjaya terakhir disimpan.

const GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const PREVIEW_PERABOT := "res://scene/level_3/build_system/SolarModule/SolarModulePreview.tscn"
const ACTUAL_PERABOT := "res://scene/level_3/build_system/SolarModule/SolarModuleActual.tscn"
const MENU_SCENE := "res://scene/main_menu/main_menu.tscn"
const FAIL_IDENTITI := "user://multiplayer_identiti.cfg"
const ID_STEEL := "item_0009"
const EMAIL_MP := "uji.bug.mp@shootingstar.test"
const NAMA_MP := "UjiBugMP"

class AsteroidUjian extends Node2D:
	func boleh_bina_di(_pos: Vector2) -> bool:
		return true

class KesihatanPalsu extends Node:
	var is_dead: bool = false
	var hp: int = 10

var lulus: bool = true
var _email_lama: String = ""
var _nama_lama: String = ""

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu_frame(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame

func _tengah(grid: Node2D, g: Vector2i) -> Vector2:
	return grid.to_global(grid.call("_tengah_sel", g))

func _tanda_ada(grid: Node2D, nama: String, g: Vector2i) -> bool:
	var d = grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)

func _set_steel(q: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [{
		"id": ID_STEEL, "nama": "Steel", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": q,
	}])

func _inv_steel() -> int:
	return int(get_node("/root/InventoryManager").call("bilangan_item", ID_STEEL))

func _bina_grid_dengan_pemain(dalam_kapal: bool) -> Dictionary:
	var akar := Node2D.new()
	akar.name = "AkarUji"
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
	if dalam_kapal:
		pemain.add_to_group("DalamKapal")
		pemain.set_meta("dalam_kapal", true)
	akar.add_child(pemain)
	var grid: Node2D = GRID_SCRIPT.new()
	grid.name = "BuildGrid"
	akar.add_child(grid)
	await _tunggu_frame(3)
	grid.set_physics_process(false)
	grid.set_process(false)
	_set_steel(99)
	return {"root": akar, "grid": grid, "pemain": pemain}

# ==========================================================
# 1. Repair pada jarak berdiri dekat sasaran
# ==========================================================
func _uji_repair() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var s: Dictionary = await _bina_grid_dengan_pemain(false)
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	var g := Vector2i(6, 6)
	var c := _tengah(grid, g)
	grid.call("muat_data_save", {"tiles": [
		{"x": g.x, "y": g.y, "jenis": 1, "hp": 2},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	# Pemain berdiri dekat sasaran pada 24 px (di luar 20 px, dalam 28 px lama).
	pemain.global_position = c + Vector2(24.0, 0.0)
	grid.call("_pilih", 4)
	var steel_awal := _inv_steel()
	var terancang: bool = bool(grid.call("letak", g))
	var label: Label = grid.get("_label_status") as Label
	_semak(terancang and _tanda_ada(grid, "_baiki_tanda", g),
		"R1: satu tap Repair buat plan pada jarak 24 px")
	_semak(label != null and not label.text.contains("cancelled"),
		"R2: tiada mesej 'Repair plan cancelled' selepas tap pertama (%s)"
		% (label.text if label != null else ""))
	grid.call("_physics_process", 0.5)
	grid.call("_physics_process", 0.5)
	_semak(int(grid.call("hp_tile", g)) == 3 and not _tanda_ada(grid, "_baiki_tanda", g),
		"R3: repair berjaya dekat sasaran (24 px), HP pulih 3/3")
	_semak(_inv_steel() == steel_awal - 1,
		"R4: repair tolak 1 Steel (sebelum %d, kini %d)" % [steel_awal, _inv_steel()])
	_semak(label != null and label.text == "Wall repaired (1 Steel)",
		"R5: status akhir repair berjaya (%s)" % (label.text if label != null else ""))

	# Jauh 30 px: plan tidak dimulakan dan TIDAK dibatalkan sendiri.
	var gj := Vector2i(10, 6)
	grid.call("muat_data_save", {"tiles": [
		{"x": gj.x, "y": gj.y, "jenis": 1, "hp": 2},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	pemain.global_position = _tengah(grid, gj) + Vector2(30.0, 0.0)
	grid.call("letak", gj)
	grid.call("_physics_process", 0.5)
	grid.call("_physics_process", 0.5)
	_semak(int(grid.call("hp_tile", gj)) == 2 and _tanda_ada(grid, "_baiki_tanda", gj),
		"R6: jauh 30 px tidak repair dan plan kekal (tidak dibatalkan sendiri)")
	_semak(label != null and not label.text.contains("cancelled"),
		"R7: masih tiada mesej cancel automatik")

	# Tap kedua pada plan yang sama tidak lagi membatalkan repair.
	_semak(not bool(grid.call("letak", gj)) and _tanda_ada(grid, "_baiki_tanda", gj)
		and label != null and not label.text.contains("cancelled"),
		"R8: tap kedua tidak membatalkan plan repair")
	# Butang Cancel biru batalkan semua plan dan tutup mod Repair.
	_semak(bool(grid.call("batal_semua_baiki")) and not _tanda_ada(grid, "_baiki_tanda", gj)
		and int(grid.get("_mod")) == -1 and not bool(GRID_SCRIPT.mod_aktif),
		"R9: Cancel biru batalkan plan repair dan reset mod")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# 2. Build Home dan perabot terkunci dalam kapal (SP + server MP)
# ==========================================================
func _uji_kunci_kapal() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	var s: Dictionary = await _bina_grid_dengan_pemain(true)
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	_semak(bool(grid.call("_dalam_kapal_bina")) and KetukanDunia.pemain_dalam_kapal(grid),
		"K1: SP mengesan pemain dalam kapal")

	# Home build terkunci: menu tak buka, mod tak boleh dipilih, letak ditolak.
	grid.call("_on_rumah_toggled", true)
	_semak(not bool(grid.get("_buka")), "K2: butang Home tidak buka menu dalam kapal (SP)")
	grid.call("_pilih", 0)
	_semak(int(grid.get("_mod")) == -1 and not bool(GRID_SCRIPT.mod_aktif),
		"K3: mod Floor tidak boleh dipilih dalam kapal (SP)")
	grid.set("_mod", 1)
	var g_home := Vector2i(3, 3)
	_semak(not bool(grid.call("letak", g_home)) and not _tanda_ada(grid, "_rancang", g_home),
		"K4: letak Floor/Wall ditolak dalam kapal (SP)")
	grid.set("_mod", -1)

	# Build perabot terkunci: BuildManager menolak mulakan mod bina.
	var bm: Node = get_node("/root/BuildManager")
	bm.call("tamatkan_pembinaan")
	bm.call("mulakan_pembinaan", PREVIEW_PERABOT, ACTUAL_PERABOT)
	_semak(not bool(bm.get("mod_pembinaan")) and bm.get("hologram_aktif") == null,
		"K5: build perabot tidak boleh bermula dalam kapal (SP)")

	# Server MP menolak build_tap Home dan mesej bina perabot dalam kapal,
	# tetapi kapal_baiki (repair kapal dalam kapal) masih dibenarkan.
	var srv: Node = load("res://server/server_storage.gd").new()
	add_child(srv)
	srv.set("_dunia", s["root"])
	srv.set("_klien", {7: {
		"email": EMAIL_MP, "pos": _tengah(grid, Vector2i(3, 3)),
		"dalam_kapal": true, "siap": true, "putus": false,
		"jenis_sambungan": "ws", "ws": null,
	}})
	srv.set("_inventori_klien", {EMAIL_MP: []})
	srv.call("_build_tap", 7, {"jenis": 0, "x": g_home.x, "y": g_home.y})
	_semak(not _tanda_ada(grid, "_rancang", g_home) and int(grid.get("_mod")) == -1,
		"K6: server MP tolak build_tap Home bila pemain dalam kapal")
	_semak(bool(srv.call("_mesej_bina_disekat_kapal", "build_tap"))
		and bool(srv.call("_mesej_bina_disekat_kapal", "smelter_plan"))
		and bool(srv.call("_mesej_bina_disekat_kapal", "smelter_bina")),
		"K7: server MP sekat mesej build Home dan build perabot dalam kapal")
	_semak(not bool(srv.call("_mesej_bina_disekat_kapal", "kapal_baiki")),
		"K8: repair kapal (kapal_baiki) masih dibenarkan dalam kapal")
	srv.queue_free()

	# Turun kapal: build kembali normal.
	pemain.remove_from_group("DalamKapal")
	pemain.set_meta("dalam_kapal", false)
	_semak(not bool(grid.call("_dalam_kapal_bina")),
		"K9: selepas turun kapal, semakan kapal kembali false")
	grid.call("_on_rumah_toggled", true)
	grid.call("_pilih", 0)
	_semak(bool(grid.get("_buka")) and int(grid.get("_mod")) == 0,
		"K10: menu Home dan mod Floor boleh guna semula selepas turun kapal")
	pemain.global_position = _tengah(grid, g_home)
	_semak(bool(grid.call("letak", g_home)) and _tanda_ada(grid, "_rancang", g_home),
		"K11: letak plan Floor berjaya semula selepas turun kapal")
	bm.call("mulakan_pembinaan", PREVIEW_PERABOT, ACTUAL_PERABOT)
	_semak(bool(bm.get("mod_pembinaan")) and bm.get("hologram_aktif") != null,
		"K12: build perabot boleh bermula semula selepas turun kapal")
	bm.call("tamatkan_pembinaan")
	grid.call("tutup_mod")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# 3. Nama dan email menu Multiplayer kekal
# ==========================================================
func _uji_identiti_mp() -> void:
	var cfg_lama := ConfigFile.new()
	if cfg_lama.load(FAIL_IDENTITI) == OK:
		_email_lama = str(cfg_lama.get_value("multiplayer", "email", ""))
		_nama_lama = str(cfg_lama.get_value("multiplayer", "nama", ""))
	if FileAccess.file_exists(FAIL_IDENTITI):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_IDENTITI))

	var menu: Node = load(MENU_SCENE).instantiate()
	add_child(menu)
	await _tunggu_frame(3)
	var mp: Control = menu.get_node("UIRoot/HalamanMultiplayer")
	var input_nama: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputNama")
	var input_email: LineEdit = menu.get_node("UIRoot/HalamanMultiplayer/Panel/Isi/InputEmail")
	menu.call("_tunjuk_halaman_multiplayer")
	await _tunggu_frame()
	_semak(mp.visible and input_nama.text == "" and input_email.text == "",
		"M1: menu MP kosong bila tiada identiti tersimpan")

	# Sambungan berjaya pertama: simpan.
	input_nama.text = "NamaSatu"
	input_email.text = "nama.satu@shootingstar.test"
	menu.set("_menyambung_multiplayer", true)
	menu.call("_on_network_bersambung")
	await _tunggu_frame()
	# Tutup dan buka semula halaman MP: nilai mesti terisi semula.
	menu.call("_on_kembali_multiplayer")
	menu.call("_tunjuk_halaman_multiplayer")
	await _tunggu_frame()
	_semak(input_nama.text == "NamaSatu" and input_email.text == "nama.satu@shootingstar.test",
		"M2: nama/email diisi semula selepas menu MP ditutup dan dibuka")

	# Cuba gagal dengan nama lain: nilai berjaya terakhir tidak ditimpa.
	input_nama.text = "NamaGagal"
	input_email.text = "gagal@shootingstar.test"
	menu.set("_menyambung_multiplayer", true)
	menu.call("_on_network_gagal")
	menu.call("_tunjuk_halaman_multiplayer")
	await _tunggu_frame()
	_semak(input_nama.text == "NamaSatu" and input_email.text == "nama.satu@shootingstar.test",
		"M3: cubaan gagal tidak menimpa identiti berjaya terakhir")

	# Sambungan berjaya kedua: nama terakhir ini yang diisi semula.
	input_nama.text = NAMA_MP
	input_email.text = EMAIL_MP
	menu.set("_menyambung_multiplayer", true)
	menu.call("_on_network_bersambung")
	await _tunggu_frame()
	menu.call("_on_kembali_multiplayer")
	menu.call("_tunjuk_halaman_multiplayer")
	await _tunggu_frame()
	_semak(input_nama.text == NAMA_MP and input_email.text == EMAIL_MP,
		"M4: nama dan email sambungan berjaya terakhir diisi semula")

	var cfg := ConfigFile.new()
	var ok_cfg := cfg.load(FAIL_IDENTITI) == OK
	_semak(ok_cfg and str(cfg.get_value("multiplayer", "nama", "")) == NAMA_MP
		and str(cfg.get_value("multiplayer", "email", "")) == EMAIL_MP,
		"M5: identiti disimpan dalam fail tetapan MP setempat (%s)" % FAIL_IDENTITI)
	_semak(not bool(SaveManager.get("sesi_mp")),
		"M6: data MP tidak disimpan ke dalam sesi/save singleplayer")

	menu.queue_free()
	await _tunggu_frame()
	# Pulihkan identiti asal pengguna (jika ada) supaya ujian tidak mengubah data.
	if FileAccess.file_exists(FAIL_IDENTITI):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_IDENTITI))
	if _nama_lama != "" or _email_lama != "":
		var cfg_pulih := ConfigFile.new()
		cfg_pulih.set_value("multiplayer", "nama", _nama_lama)
		cfg_pulih.set_value("multiplayer", "email", _email_lama)
		cfg_pulih.save(FAIL_IDENTITI)

func _jalan() -> void:
	await _tunggu_frame(2)
	await _uji_repair()
	await _uji_kunci_kapal()
	await _uji_identiti_mp()
	print("LULUS=", lulus)
	await _tunggu_frame()
	get_tree().quit(0 if lulus else 1)
