extends Node2D

## Ujian headless: butang Home build system dan jarak trigger build/repair/demolish.
## Meliputi:
##   - repair selepas build, mod tukar berulang, tekan Home dua kali,
##     tutup/buka panel, mati dan respawn;
##   - pemain jauh (> JARAK_BINA) tidak trigger, dekat (<= JARAK_BINA) trigger
##     untuk build dan demolish; repair guna JARAK_REPAIR (28 px seperti
##     sebelum 3beef53) supaya berdiri sebelah sasaran tetap berjaya;
##   - kerja setengah jalan tidak mengunci repair tile lain;
##   - laluan server MP (_build_tap + _kemas_kini_*): jarak, bahan, keadaan bangunan.
## Fail data server sebenar disandarkan dan dipulihkan di akhir ujian.

const GRID_SCRIPT := preload("res://scene/level_3/build_system/BuildGrid.gd")
const RESPAWN_SCRIPT := preload("res://scene/astro/RespawnComponent.gd")
const FAIL_SERVER := [
	"user://grid_binaan.json",
	"user://pemain_inventori.json",
]
const JARAK_BINA_HARAP: float = 20.0
const JARAK_REPAIR_HARAP: float = 28.0
const ID_STEEL := "item_0009"

class AsteroidUjian extends Node2D:
	func boleh_bina_di(_pos: Vector2) -> bool:
		return true

class KesihatanPalsu extends Node:
	var is_dead: bool = false
	var hp: int = 10

var lulus: bool = true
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

func _steel_profil(q: int) -> Dictionary:
	return {"id": ID_STEEL, "nama": "Steel", "ikon": null,
		"ikon_path": "", "scene_path": "", "kuantiti": q}

func _set_inv(q: int) -> void:
	var inv := get_node("/root/InventoryManager")
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", [_steel_profil(q)])

func _inv_jumlah() -> int:
	return int(get_node("/root/InventoryManager").call("bilangan_item", ID_STEEL))

func _sediakan_sp() -> Dictionary:
	var akar := Node2D.new()
	akar.name = "AkarUjian"
	add_child(akar)
	var asteroid := AsteroidUjian.new()
	asteroid.name = "Asteroid"
	asteroid.add_to_group("Asteroid")
	akar.add_child(asteroid)
	var pemain := CharacterBody2D.new()
	pemain.name = "PemainUjian"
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
	_set_inv(99)
	return {"root": akar, "grid": grid, "pemain": pemain, "hc": hc}

func _tengah(grid: Node2D, g: Vector2i) -> Vector2:
	return grid.to_global(grid.call("_tengah_sel", g))

func _tile_jenis(grid: Node2D, g: Vector2i) -> int:
	var t = grid.get("_tile")
	if typeof(t) != TYPE_DICTIONARY:
		return -1
	return int((t as Dictionary).get(g, -1))

func _tanda_ada(grid: Node2D, nama: String, g: Vector2i) -> bool:
	var d = grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)

func _kemajuan_ada(grid: Node2D, nama: String, g: Vector2i) -> bool:
	var d = grid.get(nama)
	return typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(g)

func _tick(grid: Node2D, delta: float = 0.5, kali: int = 3) -> void:
	for _i in kali:
		grid.call("_physics_process", delta)

func _buka_home(grid: Node2D) -> Button:
	var rumah: Button = grid.get("_butang_rumah") as Button
	if not rumah.button_pressed:
		rumah.button_pressed = true
	return rumah

func _tutup_home(grid: Node2D) -> Button:
	var rumah: Button = grid.get("_butang_rumah") as Button
	if rumah.button_pressed:
		rumah.button_pressed = false
	return rumah

func _klik_kanan(pos_skrin: Vector2) -> void:
	var tekan := InputEventMouseButton.new()
	tekan.button_index = MOUSE_BUTTON_RIGHT
	tekan.position = pos_skrin
	tekan.global_position = pos_skrin
	tekan.pressed = true
	tekan.button_mask = MOUSE_BUTTON_MASK_RIGHT
	tekan.device = 0
	get_viewport().push_input(tekan, true)
	await get_tree().process_frame
	var lepas := InputEventMouseButton.new()
	lepas.button_index = MOUSE_BUTTON_RIGHT
	lepas.position = pos_skrin
	lepas.global_position = pos_skrin
	lepas.pressed = false
	lepas.button_mask = 0
	lepas.device = 0
	get_viewport().push_input(lepas, true)
	await get_tree().process_frame

func _home_bersih(grid: Node2D, nama: String) -> bool:
	var rumah: Button = grid.get("_butang_rumah") as Button
	var pilihan_ok := true
	for b in grid.get("_butang"):
		if (b as Button).button_pressed:
			pilihan_ok = false
	var ok: bool = not bool(grid.get("_buka")) \
		and int(grid.get("_mod")) == -1 \
		and not bool(GRID_SCRIPT.mod_aktif) \
		and not rumah.button_pressed \
		and pilihan_ok \
		and int(grid.get("_jari")) == -1 \
		and not bool(grid.get("_ada_hantu"))
	_semak(ok, "%s: state Home bersih (mod -1, butang lepas, tiada input tertinggal)" % nama)
	return ok

func _jalan() -> void:
	await _tunggu_frame()
	_semak(is_equal_approx(float(GRID_SCRIPT.JARAK_BINA), JARAK_BINA_HARAP),
		"J1: JARAK_BINA = %.1f px untuk build/demolish" % float(GRID_SCRIPT.JARAK_BINA))
	_semak(float(GRID_SCRIPT.JARAK_BINA) > 8.0 and float(GRID_SCRIPT.JARAK_BINA) < 28.0,
		"J2: jarak build dalam julat munasabah (> separuh tile 8 px, < nilai lama 28 px)")
	_semak(is_equal_approx(float(GRID_SCRIPT.JARAK_REPAIR), JARAK_REPAIR_HARAP),
		"J3: JARAK_REPAIR = %.1f px (jarak repair sebelum 3beef53)" % float(GRID_SCRIPT.JARAK_REPAIR))
	await _uji_sp_repair_selepas_build()
	await _uji_sp_tukar_mod_dan_double_home()
	await _uji_sp_jarak_build_repair_demolish()
	await _uji_sp_progress_tidak_kunci_repair_lain()
	await _uji_sp_mati_respawn()
	await _uji_sp_klik_kanan_batal()
	await _uji_server_mp()
	print("LULUS=%s" % lulus)
	await _tunggu_frame()
	get_tree().quit(0 if lulus else 1)

# ==========================================================
# SP: repair selepas build
# ==========================================================
func _uji_sp_repair_selepas_build() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	var g := Vector2i(5, 5)
	pemain.global_position = _tengah(grid, g)
	var rumah := _buka_home(grid)
	_semak(bool(grid.get("_buka")), "R0: butang Home buka menu")

	grid.call("_pilih", 0) # Floor
	_semak(int(grid.get("_mod")) == 0 and rumah.button_pressed,
		"R1: pilih Floor, butang Home kekal pressed")
	_semak(bool(grid.call("letak", g)), "R2: tap tile buat plan Floor")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, g) == 0, "R3: Floor siap dibina")

	grid.call("_pilih", 1) # Wall
	_semak(int(grid.get("_mod")) == 1, "R4: tukar ke Wall selepas build")
	_semak(bool(grid.call("letak", g)), "R5: plan Wall di atas Floor")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, g) == 1 and int(grid.call("hp_tile", g)) == 3,
		"R6: Wall siap (HP 3/3)")

	_semak(not bool(grid.call("kena_serangan", g)) and int(grid.call("hp_tile", g)) == 2,
		"R7: Wall rosak 2/3")
	var steel_sebelum: int = _inv_jumlah()
	grid.call("_pilih", 4) # Repair
	_semak(bool(grid.call("letak", g)) and _tanda_ada(grid, "_baiki_tanda", g),
		"R8: Repair plan tercipta selepas build")
	_tick(grid, 0.5, 3)
	_semak(int(grid.call("hp_tile", g)) == 3 and not _tanda_ada(grid, "_baiki_tanda", g),
		"R9: Repair siap, HP pulih 3/3")
	_semak(_inv_jumlah() == steel_sebelum - 1,
		"R10: Repair tolak 1 Steel (sebelum %d, kini %d)" % [steel_sebelum, _inv_jumlah()])
	_semak(int(grid.get("_mod")) == 4 and rumah.button_pressed,
		"R11: mod Repair kekal aktif dan butang Home masih pressed")

	# Repair kali kedua tanpa tutup Home.
	_semak(not bool(grid.call("kena_serangan", g)), "R12: Wall rosak lagi 2/3")
	_semak(bool(grid.call("letak", g)) and _tanda_ada(grid, "_baiki_tanda", g),
		"R13: Repair plan kedua berjaya selepas repair pertama")
	_tick(grid, 0.5, 3)
	_semak(int(grid.call("hp_tile", g)) == 3, "R14: Repair kedua siap, HP 3/3")

	# Tutup Home, buka semula, repair masih boleh digunakan.
	_tutup_home(grid)
	_home_bersih(grid, "R15")
	await get_tree().create_timer(0.3).timeout
	_semak(not (grid.get("_kumpulan") as Control).visible,
		"R15b: menu pilihan Home tersembunyi selepas animasi tutup")
	_buka_home(grid)
	grid.call("_pilih", 4)
	_semak(int(grid.get("_mod")) == 4, "R16: Repair boleh dipilih semula selepas Home ditutup/buka")
	_semak(not bool(grid.call("kena_serangan", g)) and bool(grid.call("letak", g)),
		"R17: plan Repair ketiga tercipta")
	_tick(grid, 0.5, 3)
	_semak(int(grid.call("hp_tile", g)) == 3, "R18: Repair ketiga siap")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# SP: tukar mod berulang, tekan Home dua kali, buka/tutup
# ==========================================================
func _uji_sp_tukar_mod_dan_double_home() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var rumah: Button = grid.get("_butang_rumah") as Button
	var semua_ok := true
	for i in 10:
		_buka_home(grid)
		var jenis: int = i % 5
		grid.call("_pilih", jenis)
		if int(grid.get("_mod")) != jenis or not bool(GRID_SCRIPT.mod_aktif) or not rumah.button_pressed:
			semua_ok = false
		_tutup_home(grid)
		if bool(grid.get("_buka")) or int(grid.get("_mod")) != -1 or bool(GRID_SCRIPT.mod_aktif) or rumah.button_pressed:
			semua_ok = false
		# Tekan Home dua kali pantas: buka -> tutup -> buka.
		rumah.button_pressed = true
		if not bool(grid.get("_buka")):
			semua_ok = false
		rumah.button_pressed = false
		if bool(grid.get("_buka")):
			semua_ok = false
		rumah.button_pressed = true
		if not bool(grid.get("_buka")):
			semua_ok = false
		# Isyarat toggled berulang dengan nilai sama tidak merosakkan state.
		grid.call("_on_rumah_toggled", true)
		if not bool(grid.get("_buka")):
			semua_ok = false
		_tutup_home(grid)
		if int(grid.get("_mod")) != -1:
			semua_ok = false
	_semak(semua_ok, "M1: 10 kitaran tukar mod + Home dua kali sentiasa kembali bersih")
	_home_bersih(grid, "M2")

	# Mod aktif kemudian ditutup oleh panel lain (tutup_mod) berulang kali.
	_buka_home(grid)
	grid.call("_pilih", 1)
	grid.set("_jari", 3)
	grid.set("_ada_hantu", true)
	grid.call("tutup_mod")
	_home_bersih(grid, "M3: tutup_mod (buka panel lain) reset mod dan input")
	grid.call("tutup_mod")
	_home_bersih(grid, "M4: tutup_mod bila sudah tertutup kekal bersih")

	# Tutup mod bila mod dipilih tetapi menu ditutup secara paksa.
	_buka_home(grid)
	grid.call("_pilih", 2)
	grid.set("_buka", false)
	grid.call("tutup_mod")
	_home_bersih(grid, "M5: mod tersangkut tanpa menu dapat dibersihkan")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# SP: jarak trigger build / demolish / repair
# ==========================================================
func _uji_sp_jarak_build_repair_demolish() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	_buka_home(grid)

	# --- Build ---
	var gb := Vector2i(10, 10)
	var cb := _tengah(grid, gb)
	pemain.global_position = cb + Vector2(24.0, 0.0) # > 20, < 28 lama
	grid.call("_pilih", 0)
	_semak(bool(grid.call("letak", gb)), "D1: plan Floor dibuat")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gb) == -1 and not _kemajuan_ada(grid, "_bina_kemajuan", gb),
		"D2: Build jauh (24 px > %.0f) tidak trigger" % JARAK_BINA_HARAP)
	pemain.global_position = cb + Vector2(20.5, 0.0)
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gb) == -1, "D3: Build pada 20.5 px masih tidak trigger")
	pemain.global_position = cb + Vector2(19.5, 0.0)
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gb) == 0, "D4: Build dekat (19.5 px <= %.0f) trigger" % JARAK_BINA_HARAP)

	# --- Demolish ---
	var gd := Vector2i(12, 10)
	var cd := _tengah(grid, gd)
	grid.call("muat_data_save", {"tiles": [{"x": gd.x, "y": gd.y, "jenis": 1, "hp": 3}], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	_semak(_tile_jenis(grid, gd) == 1, "D5: tile Wall sedia untuk demolish")
	pemain.global_position = cd + Vector2(24.0, 0.0)
	grid.call("_pilih", 3) # Erase
	_semak(bool(grid.call("padam", gd)) and _tanda_ada(grid, "_padam_tanda", gd),
		"D6: tanda demolish dibuat")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gd) == 1, "D7: Demolish jauh (24 px) tidak trigger")
	pemain.global_position = cd + Vector2(19.5, 0.0)
	_tick(grid, 0.5, 3)
	_semak(not _tanda_ada(grid, "_padam_tanda", gd) and _tile_jenis(grid, gd) == -1,
		"D8: Demolish dekat (19.5 px) trigger dan tile hilang")

	# --- Repair ---
	var gr := Vector2i(14, 10)
	var cr := _tengah(grid, gr)
	grid.call("muat_data_save", {"tiles": [{"x": gr.x, "y": gr.y, "jenis": 1, "hp": 2}], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	_semak(_tile_jenis(grid, gr) == 1 and int(grid.call("hp_tile", gr)) == 2,
		"D9: tile Wall rosak 2/3 sedia untuk repair")
	pemain.global_position = cr + Vector2(30.0, 0.0)
	grid.call("_pilih", 4)
	_semak(bool(grid.call("letak", gr)) and _tanda_ada(grid, "_baiki_tanda", gr),
		"D10: tanda repair dibuat")
	_tick(grid, 0.5, 3)
	_semak(int(grid.call("hp_tile", gr)) == 2 and not _kemajuan_ada(grid, "_baiki_kemajuan", gr),
		"D11: Repair jauh (30 px > 28) tidak trigger dan plan kekal")
	pemain.global_position = cr + Vector2(24.0, 0.0)
	_tick(grid, 0.5, 3)
	_semak(int(grid.call("hp_tile", gr)) == 3, "D12: Repair dekat (24 px <= 28) trigger dan HP pulih")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# SP: kerja setengah jalan tidak mengunci repair tile lain
# ==========================================================
func _uji_sp_progress_tidak_kunci_repair_lain() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	_buka_home(grid)
	var ga := Vector2i(20, 10)
	var gb := Vector2i(24, 10)
	var ca := _tengah(grid, ga)
	var cb := _tengah(grid, gb)
	grid.call("muat_data_save", {"tiles": [
		{"x": ga.x, "y": ga.y, "jenis": 1, "hp": 2},
		{"x": gb.x, "y": gb.y, "jenis": 1, "hp": 2},
	], "rancang": [], "padam_tanda": [], "baiki_tanda": []})
	grid.call("_pilih", 4)
	_semak(bool(grid.call("letak", ga)) and bool(grid.call("letak", gb)),
		"P1: dua repair plan dibuat (A dan B)")
	# Mulakan repair A sedikit sahaja, kemudian tinggalkan A.
	pemain.global_position = ca
	grid.call("_kemas_kini_baiki", 0.2, ca)
	_semak(_kemajuan_ada(grid, "_baiki_kemajuan", ga) and int(grid.call("hp_tile", ga)) == 2,
		"P2: repair A bermula setengah jalan (progress wujud)")
	# Pemain pergi ke B: repair B mesti boleh jalan walaupun A belum siap.
	pemain.global_position = cb
	grid.call("_kemas_kini_baiki", 2.0, cb)
	_semak(int(grid.call("hp_tile", gb)) == 3,
		"P3: repair B siap walaupun repair A tergantung (punca repair tak boleh guna)")
	_semak(int(grid.call("hp_tile", ga)) == 2 and _kemajuan_ada(grid, "_baiki_kemajuan", ga),
		"P4: progress A kekal menunggu pemain kembali")
	# Kembali ke A: repair A siap.
	pemain.global_position = ca
	grid.call("_kemas_kini_baiki", 2.0, ca)
	_semak(int(grid.call("hp_tile", ga)) == 3,
		"P5: repair A siap bila pemain kembali dekat")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# SP: mati dan respawn tidak menyebabkan Home tersangkut
# ==========================================================
func _uji_sp_mati_respawn() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	var hc: KesihatanPalsu = s["hc"]
	_buka_home(grid)
	grid.call("_pilih", 4)
	grid.set("_jari", 2)
	grid.set("_ada_hantu", true)
	_semak(int(grid.get("_mod")) == 4, "X1: mod Repair aktif sebelum mati")
	hc.is_dead = true
	grid.call("_process", 0.1)
	_home_bersih(grid, "X2: mati menutup mod Home dan reset input sentuhan")

	# RespawnComponent juga panggil tutup_mod bila respawn.
	hc.is_dead = false
	_buka_home(grid)
	grid.call("_pilih", 4)
	var rc: Node = RESPAWN_SCRIPT.new()
	pemain.add_child(rc)
	rc.call("_tutup_mod_bina")
	_home_bersih(grid, "X3: respawn menutup mod Home")
	rc.queue_free()

	# Selepas respawn, Home dan Repair boleh digunakan semula.
	_buka_home(grid)
	grid.call("_pilih", 4)
	_semak(int(grid.get("_mod")) == 4 and bool(GRID_SCRIPT.mod_aktif),
		"X4: selepas respawn Repair boleh dipilih semula")
	_tutup_home(grid)
	_home_bersih(grid, "X5")
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# SP: klik kanan PC batal dan tutup mod bina Home
# ==========================================================
func _uji_sp_klik_kanan_batal() -> void:
	var s: Dictionary = await _sediakan_sp()
	var grid: Node2D = s["grid"]
	var pemain: Node2D = s["pemain"]
	var rumah: Button = grid.get("_butang_rumah") as Button
	var kumpulan: Control = grid.get("_kumpulan") as Control
	var label: Label = grid.get("_label_status") as Label
	var pusat: Vector2 = get_viewport().get_visible_rect().size * 0.5
	# UI lain sebagai pemerhati: klik kanan mod Home tidak boleh menekannya.
	var lapis := CanvasLayer.new()
	add_child(lapis)
	var probe := Button.new()
	probe.text = "Probe"
	probe.position = Vector2(320, 240)
	probe.size = Vector2(80, 30)
	var probe_tekan := [0]
	probe.pressed.connect(func(): probe_tekan[0] += 1)
	lapis.add_child(probe)
	await _tunggu_frame(2)

	# Setiap jenis placement Home (Floor/Wall/Door/Erase/Repair) dibatalkan
	# sepenuhnya oleh klik kanan, termasuk hantu preview dan panel pilihan.
	for jenis in [0, 1, 2, 3, 4]:
		_buka_home(grid)
		grid.call("_pilih", jenis)
		grid.set("_hantu", Vector2i(3, 3))
		grid.set("_ada_hantu", true)
		grid.set("_jari", 2)
		await _tunggu_frame(1)
		var aktif_awal: bool = int(grid.get("_mod")) == jenis \
			and bool(GRID_SCRIPT.mod_aktif) and bool(grid.get("_buka"))
		_semak(aktif_awal, "KC%d: mod Home %s aktif dengan preview sebelum klik kanan" % [jenis, GRID_SCRIPT.NAMA_JENIS[jenis]])
		await _klik_kanan(pusat)
		_semak(bool(grid.get("_label_status").text == ""),
			"KC%d: status preview Home dikosongkan selepas klik kanan" % jenis)
		_home_bersih(grid, "KC%d klik kanan batal %s" % [jenis, GRID_SCRIPT.NAMA_JENIS[jenis]])
		await get_tree().create_timer(0.25).timeout
		_semak(not kumpulan.visible and not rumah.button_pressed,
			"KC%d: panel pilihan Home tersembunyi dan butang Home dilepas" % jenis)
		_semak(is_instance_valid(probe) and probe.visible and probe_tekan[0] == 0,
			"KC%d: klik kanan tidak mengganggu butang UI lain" % jenis)

	# Klik kanan semasa panel Home terbuka tetapi belum pilih jenis: tutup panel.
	_buka_home(grid)
	_semak(bool(grid.get("_buka")) and int(grid.get("_mod")) == -1,
		"KC6: panel Home dibuka tanpa jenis dipilih")
	await _klik_kanan(pusat)
	await get_tree().create_timer(0.25).timeout
	_home_bersih(grid, "KC6 klik kanan tutup panel Home")
	_semak(not kumpulan.visible, "KC7: panel Home tertutup selepas klik kanan")

	# Selepas batal, masuk semula mod Home dan bina normal masih berjalan.
	_buka_home(grid)
	grid.call("_pilih", 0) # Floor
	var gf := Vector2i(8, 8)
	pemain.global_position = _tengah(grid, gf)
	_semak(int(grid.get("_mod")) == 0 and bool(GRID_SCRIPT.mod_aktif),
		"KC8: boleh masuk semula mod Home dan pilih Floor selepas klik kanan")
	_semak(bool(grid.call("letak", gf)), "KC9: plan Floor dibuat selepas masuk semula")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gf) == 0, "KC10: Floor siap dibina seperti biasa")
	grid.call("_pilih", 1) # Wall
	_semak(bool(grid.call("letak", gf)), "KC11: plan Wall di atas Floor dibuat")
	_tick(grid, 0.5, 3)
	_semak(_tile_jenis(grid, gf) == 1, "KC12: Wall siap dibina seperti biasa")
	# Klik kanan lagi selepas build masih boleh menutup mod dengan bersih.
	grid.set("_ada_hantu", true)
	await _klik_kanan(pusat)
	await get_tree().create_timer(0.25).timeout
	_home_bersih(grid, "KC13 klik kanan selepas build")
	_semak(not kumpulan.visible and probe_tekan[0] == 0,
		"KC14: panel tertutup dan UI lain masih tidak terganggu")

	# Klik kanan bila Home tidak aktif tidak menjejaskan UI lain.
	await _klik_kanan(probe.global_position + probe.size * 0.5)
	_semak(is_instance_valid(probe) and probe.visible and probe_tekan[0] == 0
		and not bool(grid.get("_buka")) and int(grid.get("_mod")) == -1,
		"KC15: klik kanan tanpa mod Home tidak mengganggu UI lain")
	lapis.queue_free()
	s["root"].queue_free()
	await _tunggu_frame()

# ==========================================================
# MP: laluan server (jarak, bahan, keadaan bangunan)
# ==========================================================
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

## Tiru server_sesi.gd: sediakan inventori email dalam InventoryManager sebelum
## kerja grid, kemudian simpan semula ke inventori server selepas kerja.
func _srv_muat_inv(srv, email: String) -> void:
	srv.call("_grid_sediakan_inventori", email)

func _srv_simpan_inv(srv, email: String) -> void:
	var inv := get_node("/root/InventoryManager")
	var senarai = inv.get("senarai_barang")
	srv.set("_inventori_klien", {email: (senarai as Array).duplicate(true) if typeof(senarai) == TYPE_ARRAY else []})
	inv.set("_memulihkan", false)

func _uji_server_mp() -> void:
	_sandaran_fail_server()
	_set_inv(50)
	var akar := Node2D.new()
	akar.name = "DuniaUjianMP"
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
	var email := "ujihome@shootingstar.test"
	var inv_awal: Array = [{
		"id": ID_STEEL, "nama": "Steel", "ikon_path": "", "scene_path": "",
		"kuantiti": 50,
	}]
	srv.set("_dunia", akar)
	srv.set("_klien", {7: {"email": email, "pos": _tengah(grid, Vector2i(6, 6)),
		"dalam_kapal": false, "siap": false, "putus": false,
		"jenis_sambungan": "ws", "ws": null}})
	srv.set("_inventori_klien", {email: inv_awal})

	var g := Vector2i(6, 6)
	var c := _tengah(grid, g)
	var jauh := c + Vector2(24.0, 0.0)
	var dekat := c + Vector2(19.5, 0.0)
	var jauh_baiki := c + Vector2(30.0, 0.0)
	var dekat_baiki := c + Vector2(24.0, 0.0)

	# Jenis tidak sah ditolak server.
	srv.call("_build_tap", 7, {"jenis": 99, "x": 9, "y": 9})
	var rancang = grid.get("_rancang")
	_semak(typeof(rancang) == TYPE_DICTIONARY and (rancang as Dictionary).is_empty()
		and int(grid.get("_mod")) == -1 and not bool(GRID_SCRIPT.mod_aktif),
		"S1: server tolak jenis mod tidak sah dan state Home server bersih")

	# --- Server build: jarak dan bahan ---
	srv.call("_build_tap", 7, {"jenis": 0, "x": g.x, "y": g.y})
	_semak(_tanda_ada(grid, "_rancang", g) and int(grid.get("_mod")) == -1
		and not bool(GRID_SCRIPT.mod_aktif),
		"S2: server terima plan Floor, mod server reset -1")
	_semak(_srv_steel(srv, email) == 50, "S3: bahan belum ditolak semasa merancang")
	_srv_muat_inv(srv, email)
	grid.call("_kemas_kini_pembinaan", 0.5, jauh)
	grid.call("_kemas_kini_pembinaan", 0.5, jauh)
	_semak(_tile_jenis(grid, g) == -1 and not _kemajuan_ada(grid, "_bina_kemajuan", g),
		"S4: server tidak bina bila pemain jauh (24 px > %.0f)" % JARAK_BINA_HARAP)
	grid.call("_kemas_kini_pembinaan", 0.5, dekat)
	grid.call("_kemas_kini_pembinaan", 0.5, dekat)
	_srv_simpan_inv(srv, email)
	_semak(_tile_jenis(grid, g) == 0, "S5: server bina Floor bila pemain dekat (19.5 px)")
	_semak(_srv_steel(srv, email) == 49,
		"S6: server tolak 1 Steel untuk Floor (kini %d)" % _srv_steel(srv, email))

	# --- Server Wall di atas Floor ---
	srv.call("_build_tap", 7, {"jenis": 1, "x": g.x, "y": g.y})
	_srv_muat_inv(srv, email)
	grid.call("_kemas_kini_pembinaan", 0.5, dekat)
	grid.call("_kemas_kini_pembinaan", 0.5, dekat)
	_srv_simpan_inv(srv, email)
	_semak(_tile_jenis(grid, g) == 1 and int(grid.call("hp_tile", g)) == 3,
		"S7: server bina Wall di atas Floor selepas Floor siap (HP 3/3)")
	_semak(_srv_steel(srv, email) == 46,
		"S8: server tolak 3 Steel untuk Wall (kini %d)" % _srv_steel(srv, email))

	# Server tolak Wall di sel tanpa lantai (keadaan bangunan).
	var g_kosong := Vector2i(15, 6)
	srv.call("_build_tap", 7, {"jenis": 1, "x": g_kosong.x, "y": g_kosong.y})
	_semak(not _tanda_ada(grid, "_rancang", g_kosong),
		"S9: server tolak Wall tanpa Floor")

	# --- Server repair: rosak, jarak, bahan, keadaan ---
	grid.call("kena_serangan", g)
	_semak(int(grid.call("hp_tile", g)) == 2, "S10: Wall rosak 2/3")
	srv.call("_build_tap", 7, {"jenis": 4, "x": g.x, "y": g.y})
	_semak(_tanda_ada(grid, "_baiki_tanda", g), "S11: server terima plan Repair")
	_srv_muat_inv(srv, email)
	grid.call("_kemas_kini_baiki", 0.5, jauh_baiki)
	grid.call("_kemas_kini_baiki", 0.5, jauh_baiki)
	_semak(int(grid.call("hp_tile", g)) == 2 and not _kemajuan_ada(grid, "_baiki_kemajuan", g),
		"S12: server tidak repair bila pemain jauh (30 px > 28)")
	grid.call("_kemas_kini_baiki", 0.5, dekat_baiki)
	grid.call("_kemas_kini_baiki", 0.5, dekat_baiki)
	_srv_simpan_inv(srv, email)
	_semak(int(grid.call("hp_tile", g)) == 3, "S13: server repair bila pemain dekat (24 px <= 28)")
	_semak(_srv_steel(srv, email) == 45,
		"S14: server tolak 1 Steel untuk repair (kini %d)" % _srv_steel(srv, email))
	# Repair pada tile penuh ditolak.
	srv.call("_build_tap", 7, {"jenis": 4, "x": g.x, "y": g.y})
	_semak(not _tanda_ada(grid, "_baiki_tanda", g),
		"S15: server tolak repair pada Wall yang sudah penuh")

	# --- Server demolish: jarak, bahan ---
	srv.call("_build_tap", 7, {"jenis": 3, "x": g.x, "y": g.y})
	_semak(_tanda_ada(grid, "_padam_tanda", g), "S16: server terima tanda demolish")
	_srv_muat_inv(srv, email)
	grid.call("_kemas_kini_nyahbina", 0.5, jauh)
	grid.call("_kemas_kini_nyahbina", 0.5, jauh)
	_semak(_tile_jenis(grid, g) == 1, "S17: server tidak demolish bila pemain jauh (24 px)")
	grid.call("_kemas_kini_nyahbina", 0.5, dekat)
	grid.call("_kemas_kini_nyahbina", 0.5, dekat)
	_srv_simpan_inv(srv, email)
	_semak(_tile_jenis(grid, g) == 0, "S18: server demolish Wall -> lantai bawah dipulihkan")
	_semak(_srv_steel(srv, email) == 48,
		"S19: server pulangkan 3 Steel demolish struktur utuh (kini %d)" % _srv_steel(srv, email))

	# Server guna JARAK_BINA yang sama dengan klien (20 px).
	_semak(not bool(grid.call("_pemain_dekat", g, c + Vector2(20.5, 0.0)))
		and bool(grid.call("_pemain_dekat", g, c + Vector2(19.5, 0.0))),
		"S20: semakan jarak build server = %.1f px (20.5 tak trigger, 19.5 trigger)" % float(GRID_SCRIPT.JARAK_BINA))
	_semak(not bool(grid.call("_pemain_dekat_repair", g, c + Vector2(28.5, 0.0)))
		and bool(grid.call("_pemain_dekat_repair", g, c + Vector2(27.5, 0.0))),
		"S21: semakan jarak repair server = %.1f px (28.5 tak trigger, 27.5 trigger)" % float(GRID_SCRIPT.JARAK_REPAIR))

	srv.queue_free()
	akar.queue_free()
	await _tunggu_frame()
	_pulih_fail_server()
