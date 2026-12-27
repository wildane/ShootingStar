extends Node2D

## Ujian regresi SP: simpan/load ketika pemain dalam kapal.
## - Fail save simpan status dalam_kapal dan kapal mana.
## - Selepas load, pemain kembali dalam kapal: tersembunyi, ikut posisi kapal,
##   HUD kapal aktif dan butang Exit berfungsi.
## - Kalau kapal tiada atau nama tidak sepadan, pemain muncul berjalan kaki
##   di posisi selamat (platform).

class Pelari:
	extends Node
	const LEVEL := "res://scene/level_3/level_3.tscn"
	const MENU := "res://scene/main_menu/main_menu.tscn"
	const SHIP := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
	const SLOT := "uji_simpan_dalam_kapal"
	const NAMA_KAPAL := "KapalUjiSimpan"

	var lulus: bool = true

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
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

	func _pemain() -> Node2D:
		for p in get_tree().get_nodes_in_group("Player"):
			if is_instance_valid(p) and p is Node2D and bool(p.get_meta("local", false)):
				return p as Node2D
		return null

	func _kapal(level: Node) -> Node2D:
		if level == null:
			return null
		return level.get_node_or_null("Y_Sort_Container/" + NAMA_KAPAL) as Node2D

	func _ke_level() -> void:
		get_tree().change_scene_to_file(LEVEL)
		await _tunggu(1100)

	func _ke_menu() -> void:
		get_tree().change_scene_to_file(MENU)
		await _tunggu(500)

	func _muat_slot() -> void:
		SaveManager.tetapkan_slot(SLOT)
		await _ke_level()
		await _tunggu(600)

	func _tamat() -> void:
		SaveManager.hapus_slot(SLOT)
		SaveManager.slot_aktif = ""
		SaveManager.data_player = {}
		SaveManager.sesi_mp = false
		NetworkManager.aktif = false
		await get_tree().process_frame
		print("MOD=SP LULUS=%s" % str(lulus))
		await get_tree().process_frame
		get_tree().quit(0 if lulus else 1)

	func _jalan() -> void:
		NetworkManager.aktif = false
		NetworkManager.mod_server = false
		SaveManager.sesi_mp = false
		SaveManager.hapus_slot(SLOT)
		SaveManager.mula_permainan_baru()
		SaveManager.slot_aktif = ""
		await _ke_level()
		var level := get_tree().current_scene
		var p := _pemain()
		_semak(p != null and level != null, "K0: level SP dan pemain wujud")
		if p == null or level == null:
			await _tamat()
			return
		var ysort := level.get_node("Y_Sort_Container")
		var kapal: Node2D = SHIP.instantiate()
		kapal.name = NAMA_KAPAL
		ysort.add_child(kapal)
		kapal.global_position = p.global_position + Vector2(20.0, 0.0)
		await _tunggu(300)
		kapal.call("_togol_board")
		var naik: bool = await _tunggu_syarat(1500, func():
			return bool(kapal.get("_dipandu")) and not bool(kapal.get("_sedang_board")))
		_semak(naik and p.is_in_group("DalamKapal") and not p.visible,
			"K1: pemain naik kapal (DalamKapal, tersembunyi)")
		# Pindah kapal ke kawasan lapang dan gerak sebelum save.
		kapal.global_position = Vector2(600.0, 500.0)
		await _tunggu(150)
		var pos_awal_gerak: Vector2 = kapal.global_position
		kapal.set("_joystick_arah", Vector2.RIGHT)
		await _tunggu(350)
		kapal.set("_joystick_arah", Vector2.ZERO)
		await _tunggu(100)
		_semak(kapal.global_position.distance_to(pos_awal_gerak) > 3.0
			and p.global_position.distance_to(kapal.global_position) <= 0.5,
			"K2: kapal bergerak dan pemain ikut posisi kapal (%.2f px)"
			% p.global_position.distance_to(kapal.global_position))
		var pos_pemain_save: Vector2 = p.global_position
		var pos_kapal_save: Vector2 = kapal.global_position
		_semak(pos_pemain_save.distance_to(pos_kapal_save) <= 0.5,
			"K3: sebelum save posisi pemain sama dengan kapal (%.2f px)"
			% pos_pemain_save.distance_to(pos_kapal_save))
		get_tree().paused = true
		var ok: bool = SaveManager.simpan_ke_slot(SLOT)
		get_tree().paused = false
		_semak(ok, "K4: save ketika dalam kapal berjaya")
		var fail: Dictionary = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT))
		var pd: Dictionary = fail.get("player_data", {}) if typeof(fail.get("player_data", {})) == TYPE_DICTIONARY else {}
		_semak(bool(pd.get("dalam_kapal", false))
			and str(pd.get("kapal_nama", "")) == NAMA_KAPAL
			and str(pd.get("kapal_scene", "")).ends_with("SpaceshipActual.tscn"),
			"K5: fail save simpan status dalam_kapal dan kapal mana (%s)" % str(pd.get("kapal_nama", "")))
		_semak(absf(float(pd.get("pos_x", -1.0)) - pos_kapal_save.x) <= 0.5
			and absf(float(pd.get("pos_y", -1.0)) - pos_kapal_save.y) <= 0.5,
			"K6: posisi pemain dalam fail sama dengan posisi kapal")
		var obj_kapal := {}
		for o in fail.get("placed_objects", []):
			if typeof(o) == TYPE_DICTIONARY and str(o.get("node_name", "")) == NAMA_KAPAL:
				obj_kapal = o
		_semak(not obj_kapal.is_empty()
			and absf(float(obj_kapal.get("pos_x", -1.0)) - pos_kapal_save.x) <= 0.5
			and absf(float(obj_kapal.get("pos_y", -1.0)) - pos_kapal_save.y) <= 0.5,
			"K7: kapal disimpan dalam placed_objects di posisi sama")

		# --- Muat semula: pemain kembali dalam kapal.
		await _ke_menu()
		await _muat_slot()
		level = get_tree().current_scene
		p = _pemain()
		var k2 := _kapal(level)
		_semak(p != null and k2 != null, "L1: pemain dan kapal dipulihkan selepas load")
		if p == null or k2 == null:
			await _tamat()
			return
		_semak(bool(k2.get("_dipandu")) and p.is_in_group("DalamKapal") and not p.visible
			and not bool(k2.get("_sedang_board")),
			"L2: selepas load pemain kembali dalam kapal (dipandu, tersembunyi, DalamKapal)")
		_semak(p.global_position.distance_to(k2.global_position) <= 0.5,
			"L3: pemain ikut posisi kapal selepas load (%.2f px)"
			% p.global_position.distance_to(k2.global_position))
		_semak(k2.global_position.distance_to(pos_kapal_save) <= 0.5,
			"L4: kapal dipulihkan di posisi tersimpan")
		await _tunggu(500)
		var board: Button = k2.get("_butang_board") as Button
		var kolum = k2.get("_kolum_sisi") as Control
		var hud_ok: bool = board != null and board.is_visible_in_tree() and board.tooltip_text == "Exit" \
			and kolum != null and kolum.visible and kolum.modulate.a >= 0.99 \
			and bool(k2.get("_hud_kapal_aktif"))
		_semak(hud_ok, "L5: HUD kapal aktif dan butang Exit kelihatan")
		var pos_kapal_l: Vector2 = k2.global_position
		k2.set("_joystick_arah", Vector2.LEFT)
		await _tunggu(400)
		k2.set("_joystick_arah", Vector2.ZERO)
		await _tunggu(100)
		_semak(k2.global_position.distance_to(pos_kapal_l) > 3.0
			and p.global_position.distance_to(k2.global_position) <= 0.5,
			"L6: kapal boleh bergerak selepas load dan pemain ikut")
		k2.call("_togol_board")
		var keluar: bool = await _tunggu_syarat(1500, func():
			return not bool(k2.get("_dipandu")) and not bool(k2.get("_sedang_board")))
		_semak(keluar and p.visible and not p.is_in_group("DalamKapal"),
			"L7: butang Exit berfungsi (pemain keluar, kelihatan)")
		_semak(p.global_position.distance_to(k2.global_position) <= 56.0,
			"L8: pemain keluar dekat kapal (%.1f px)"
			% p.global_position.distance_to(k2.global_position))
		await _tunggu(400)
		_semak(board != null and board.tooltip_text == "Board",
			"L9: HUD kembali ke butang Board selepas Exit")

		# --- Kapal hilang dari save: pemain berjalan kaki di posisi selamat.
		var platform := level.get_node_or_null("PlatformSpawn") as Node2D
		var pos_selamat: Vector2 = platform.global_position if platform != null else PlatformSpawn.POSISI_SPAWN
		var fail_hilang: Dictionary = fail.duplicate(true)
		var senarai_obj: Array = []
		for o in fail_hilang.get("placed_objects", []):
			if typeof(o) == TYPE_DICTIONARY and str(o.get("node_name", "")) == NAMA_KAPAL:
				continue
			senarai_obj.append(o)
		fail_hilang["placed_objects"] = senarai_obj
		fail_hilang["player_data"]["kapal_nama"] = "KapalHilang"
		SaveManager._tulis_fail_slot(SLOT, fail_hilang)
		await _ke_menu()
		await _muat_slot()
		level = get_tree().current_scene
		p = _pemain()
		_semak(_kapal(level) == null, "M1: kapal tiada dalam save -> tiada kapal dipulihkan")
		var ok_m2: bool = p != null and p.visible and not p.is_in_group("DalamKapal") \
			and p.global_position.distance_to(pos_selamat) <= 0.5
		_semak(ok_m2, "M2: pemain muncul berjalan kaki di posisi selamat (%s)"
			% (str(p.global_position) if p != null else "null"))
		if p == null:
			await _tamat()
			return
		var sm = p.get_node_or_null("StateMachine")
		var state = sm.get("state_sekarang") if sm != null else null
		_semak(state != null and str(state.name) == "BaseState",
			"M3: state pemain BaseState selepas fallback")
		var pos_mula: Vector2 = p.global_position
		if state != null and "joystick_dir" in state:
			state.set("joystick_dir", Vector2.RIGHT)
			await _tunggu(250)
			state.set("joystick_dir", Vector2.ZERO)
			if p is CharacterBody2D:
				(p as CharacterBody2D).velocity = Vector2.ZERO
		_semak(p.global_position.x > pos_mula.x + 1.0,
			"M4: pemain boleh berjalan kaki selepas fallback")

		# --- Kapal ada tetapi nama tidak sepadan: jangan naik kapal salah.
		var fail_lain: Dictionary = fail.duplicate(true)
		fail_lain["player_data"]["kapal_nama"] = "KapalLain"
		SaveManager._tulis_fail_slot(SLOT, fail_lain)
		await _ke_menu()
		SaveManager.tetapkan_slot(SLOT)
		await _ke_menu()
		await _muat_slot()
		level = get_tree().current_scene
		p = _pemain()
		var k3 := _kapal(level)
		_semak(k3 != null and not bool(k3.get("_dipandu"))
			and p != null and p.visible and not p.is_in_group("DalamKapal")
			and p.global_position.distance_to(pos_selamat) <= 0.5,
			"M5: nama kapal tidak sepadan -> pemain berjalan di posisi selamat, bukan naik kapal salah")
		await _tamat()

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pelari := Pelari.new()
	pelari.name = "PelariSimpanKapal"
	get_tree().root.add_child.call_deferred(pelari)
