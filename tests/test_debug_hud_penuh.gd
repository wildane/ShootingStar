extends Node

## Ujian headless HUD debug bot penuh:
## - panel HUD muncul bila Bot Path ON, lengkap data, tidak telan sentuhan
## - grid navigasi snapshot bersaiz terhad + kod semak_sel
## - pemilih modul DebugPanel, paksa modul, Bot Debug OFF reset Auto
## - semua modul hantar data debug path (waypoint + fasa)
## - Bot Path OFF clear overlay + panel

const OverlayRef := preload("res://scene/level_3/BotPathOverlay.gd")
const DebugPanelRef := preload("res://scene/ui/DebugPanel.gd")
const BotMainRef := preload("res://bot/bot_main.gd")
const NavEnergiRef := preload("res://bot/energi/BotNavEnergi.gd")
const NavSmelterRef := preload("res://bot/smelter/BotNavSmelter.gd")
const NavPulihRef := preload("res://bot/pulih/BotNavPulih.gd")

class HostUji extends Node:
	var dihantar: Array = []
	func hantar_debug_path(data: Dictionary) -> void:
		dihantar.append(data.duplicate(true))
	func npc_tenaga() -> float:
		return 100.0
	func npc_tenaga_maks() -> float:
		return 100.0

class VitalUji extends Node:
	var hp := 75
	var max_hp := 100
	var tenaga := 42.0
	var max_energy := 100.0
	var hunger := 81.0
	var max_hunger := 100.0
	var thirsty := 62.0
	var max_thirsty := 100.0
	var oxygen := 93.0
	var max_oxygen := 100.0

class GridDebugUji extends Node:
	const SEBAB := ["", "batu_asteroid", "dinding", "pintu", "tiada_floor", "dinamik", "perabot", "luar_asteroid"]
	func sel_untuk(pos: Vector2) -> Vector2i:
		return Vector2i(int(floor(pos.x / 16.0)), int(floor(pos.y / 16.0)))
	func semak_sel(sel: Vector2i) -> Dictionary:
		var idx: int = absi(sel.x * 7 + sel.y * 13 + 3) % SEBAB.size()
		return {"sel": sel, "sebab": SEBAB[idx]}

class NavDebugUji extends Node:
	var snap: Dictionary = {}
	func debug_snapshot() -> Dictionary:
		return snap
	func debug_bersih() -> void:
		snap = {}
	func reset_selepas_teleport() -> void:
		pass

class InputUji extends RefCounted:
	func lepas_semua_wasd() -> void:
		pass

class BotNavUji extends Node:
	const JARAK_SAMPAI := 3.0
	const JEJARI_LALUAN := 18.0
	const MASK_HALANGAN := 2 | 4 | 8 | 16 | 128
	const HAD_GRID := 1600
	var _pemain: Node2D = null
	var bot_pulih = null
	var bot_input_energi = InputUji.new()
	var bot_input_smelter = InputUji.new()
	var bot_input_pulih = InputUji.new()
	var nav_semasa = null
	var laporan: Array = []
	func _log(_teks: String) -> void:
		pass
	func tenaga() -> float:
		return 100.0
	func _di_base() -> bool:
		return false
	func lapor_debug_path(sumber: String = "") -> void:
		var wp := 0
		var fasa := ""
		if nav_semasa != null:
			wp = (nav_semasa._debug_waypoint as Array).size()
			fasa = str(nav_semasa._debug_fasa)
		laporan.append({"sumber": sumber, "wp": wp, "fasa": fasa})

var lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	NetworkManager.bot_path_aktif = true
	NetworkManager.bot_debug_aktif = false
	NetworkManager.bot_modul_aktif = "auto"
	NetworkManager.bot_path_terakhir = {}

	var overlay = OverlayRef.new()
	add_child(overlay)
	await get_tree().process_frame
	_semak(overlay.hud_panel != null and overlay.hud_panel.visible,
		"H1: panel HUD debug muncul bila Bot Path ON")
	var hp = overlay.hud_panel
	hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var nisbah_ok := true
	for saiz_uji in [Vector2(280.0, 480.0), Vector2(720.0, 480.0)]:
		hp.size = saiz_uji
		hp.queue_redraw()
		await get_tree().process_frame
		var s_uji: float = saiz_uji.x / 720.0
		var panel_uji: Vector2 = hp.saiz_panel()
		var legend_uji: Vector2 = hp.saiz_legend()
		var ok_lebar: bool = absf(panel_uji.x / saiz_uji.x - 292.0 / 720.0) <= 0.0001 \
			and absf(panel_uji.y / saiz_uji.x - 210.0 / 720.0) <= 0.0001 \
			and absf(legend_uji.x / saiz_uji.x - 204.0 / 720.0) <= 0.0001 \
			and absf(legend_uji.y / saiz_uji.x - 196.0 / 720.0) <= 0.0001 \
			and absf(hp.margin_skala() / saiz_uji.x - 24.0 / 720.0) <= 0.0001
		var panel_bawah: float = hp.margin_skala() + panel_uji.y
		var legend_atas: float = saiz_uji.y - legend_uji.y - 6.0 * s_uji
		var ok_legend: bool = hp.bilangan_item_legend() == 11 \
			and hp.tinggi_kandungan_legend() <= legend_uji.y \
			and legend_atas > panel_bawah
		if not (ok_lebar and ok_legend):
			nisbah_ok = false
			print("  gagal nisbah ", saiz_uji, " panel=", panel_uji, " legend=", legend_uji)
	_semak(nisbah_ok,
		"H1b: nisbah panel 292/720 x 210/720, legend 204/720 x 196/720 dan margin 24/720 pada 280 dan 720 unit (11 item muat)")
	hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_semak(overlay.hud_panel != null and int(overlay.hud_panel.mouse_filter) == Control.MOUSE_FILTER_IGNORE
		and overlay.hud_panel.get_child_count() == 0,
		"H2: panel HUD tidak telan sentuhan (mouse_filter IGNORE)")

	# Data panel lengkap + grid + modul override pada bot_main.
	var host := HostUji.new()
	add_child(host)
	var bm = BotMainRef.new()
	bm.mod_npc = true
	bm.npc_host = host
	bm.debug_path_on = true
	bm.debug_bot = true
	var pemain := Node2D.new()
	pemain.name = "PemainUji"
	pemain.position = Vector2(392.0, 790.0)
	bm._pemain = pemain
	var hc := VitalUji.new()
	hc.name = "HealthComponent"
	pemain.add_child(hc)
	var ec := VitalUji.new()
	ec.name = "EnergyComponent"
	pemain.add_child(ec)
	var sp := VitalUji.new()
	sp.name = "StatusPemain"
	pemain.add_child(sp)
	var grid := GridDebugUji.new()
	grid.name = "GridDebugUji"
	add_child(grid)
	bm._debug_grid_ujian = grid
	var nav_u := NavDebugUji.new()
	nav_u.snap = {"fasa": "GRID", "waypoint": [[392.0, 790.0], [420.0, 790.0]], "sel": [[392.0, 790.0]], "pintu": {}, "pintu_arah": "DALAM > TENGAH > LUAR"}
	bm._debug_nav = {"lombong": nav_u, "asteroid": nav_u, "storage": nav_u, "energi": nav_u, "smelter": nav_u, "pulih": nav_u}
	bm._state_bot = "mine"
	var data_panel: Dictionary = bm.debug_data_lengkap()
	var vital: Dictionary = data_panel.get("vital", {})
	var grid_snap: Dictionary = data_panel.get("grid", {})
	_semak(str(data_panel.get("bot", "")) == "PesaTheBot"
		and str(data_panel.get("modul", "")) == "mine"
		and str(data_panel.get("fasa", "")) == "GRID"
		and str(data_panel.get("target", "")) != ""
		and (data_panel.get("pos", []) as Array).size() == 2
		and absf(float((data_panel["pos"] as Array)[0]) - 392.0) <= 0.01
		and absf(float((data_panel["pos"] as Array)[1]) - 790.0) <= 0.01,
		"H3: data panel lengkap (nama, modul, fasa, target, posisi)")
	_semak(int(vital.get("hp", -1)) == 75 and int(vital.get("max_hp", -1)) == 100
		and absf(float(vital.get("energy", -1.0)) - 42.0) <= 0.01
		and absf(float(vital.get("hunger", -1.0)) - 81.0) <= 0.01
		and absf(float(vital.get("thirsty", -1.0)) - 62.0) <= 0.01
		and absf(float(vital.get("oxygen", -1.0)) - 93.0) <= 0.01
		and vital.has("tool") and vital.has("tool_max"),
		"H4: vital panel lengkap (HP, energy, hunger, thirsty, oxygen, durability tool)")

	var grid_ok: bool = int(grid_snap.get("r", 0)) == 20
	var rows: Array = grid_snap.get("rows", [])
	grid_ok = grid_ok and rows.size() == 41
	var kod_sah := "0123456."
	var semua_kod := {}
	for baris in rows:
		if str(baris).length() != 41:
			grid_ok = false
		for ch in str(baris):
			if not kod_sah.contains(ch):
				grid_ok = false
			semua_kod[ch] = true
	grid_ok = grid_ok and semua_kod.size() >= 5 and "0" in semua_kod and "5" in semua_kod
	bm._pemain.global_position = Vector2(392.0, 790.0)
	# kecilkan radius untuk kelajuan ujian kod, kemudian uji had 20-24
	bm._debug_grid_cache = {}
	var grid_kecil: Dictionary = bm._debug_snapshot_grid(4)
	var rows_k: Array = grid_kecil.get("rows", [])
	_semak(int(grid_kecil.get("r", 0)) == 4 and rows_k.size() == 9 and str(rows_k[0]).length() == 9
		and semua_kod.size() >= 5 and grid_ok,
		"H5: snapshot grid bersaiz terhad ikut radius dan kod semak_sel")
	NetworkManager.bot_path_update.emit(data_panel)
	await get_tree().process_frame
	var tp: Dictionary = overlay.teks_panel()
	_semak(bool(tp.get("visible", false)) and str(tp.get("bot", "")) == "PesaTheBot"
		and str(tp.get("modul", "")) == "mine" and str(tp.get("fasa", "")) == "GRID"
		and str(tp.get("target", "")) != ""
		and not (tp.get("vital", {}) as Dictionary).is_empty(),
		"H6: overlay simpan dan papar data panel lengkap")
	_semak(overlay.hud_panel.data.has("grid") and int((overlay.hud_panel.data.get("grid", {}) as Dictionary).get("r", 0)) == 20,
		"H7: overlay sedia data grid + panel untuk dilukis")

	# Setiap modul hantar data path (waypoint + fasa) dengan modul betul.
	var modul_state := ["mine", "energi", "craft", "storage", "pulih", "hunger", "thirsty", "overweight"]
	var sumber_modul := {"mine": "lombong", "energi": "energi", "craft": "smelter", "storage": "storage", "pulih": "pulih", "hunger": "storage", "thirsty": "storage", "overweight": "storage"}
	var semua_modul_ok := true
	for m in modul_state:
		host.dihantar.clear()
		bm.set_modul_paksa(m)
		bm.lapor_debug_path(str(sumber_modul[m]))
		bm._hantar_debug_path_jika_perlu(true)
		var dm: Dictionary = host.dihantar[host.dihantar.size() - 1] if not host.dihantar.is_empty() else {}
		var okm: bool = str(dm.get("modul", "")) == m \
			and not (dm.get("waypoint", []) as Array).is_empty() \
			and str(dm.get("fasa", "")) != "" \
			and str(dm.get("modul_paksa", "")) == m \
			and not (dm.get("vital", {}) as Dictionary).is_empty()
		if not okm:
			semua_modul_ok = false
			print("  gagal modul ", m, " data=", dm)
	# asteroid source (modul mine)
	host.dihantar.clear()
	bm.set_modul_paksa("mine")
	bm.lapor_debug_path("asteroid")
	bm._hantar_debug_path_jika_perlu(true)
	var da: Dictionary = host.dihantar[host.dihantar.size() - 1] if not host.dihantar.is_empty() else {}
	_semak(semua_modul_ok and str(da.get("modul", "")) == "mine" and not (da.get("waypoint", []) as Array).is_empty(),
		"H8: semua modul (mine, asteroid, storage, energi, craft, pulih, hunger, thirsty, overweight) hantar data path")

	# Wrapper nav energi/smelter/pulih rekod waypoint + clear.
	var bot_nav := BotNavUji.new()
	add_child(bot_nav)
	var pemain_nav := Node2D.new()
	bot_nav.add_child(pemain_nav)
	pemain_nav.global_position = Vector2.ZERO
	bot_nav._pemain = pemain_nav
	var nav_ok := true
	for pasangan in [[NavEnergiRef, "energi"], [NavSmelterRef, "smelter"], [NavPulihRef, "pulih"]]:
		bot_nav.laporan.clear()
		var nav = pasangan[0].new(bot_nav)
		bot_nav.nav_semasa = nav
		var tiba: bool = await nav.jalan_ke(Vector2.ZERO, 4.0, 0.3, "dekat")
		var ada_wp := false
		var ada_clear := false
		for r in bot_nav.laporan:
			if str(r.get("sumber", "")) == pasangan[1] and int(r.get("wp", 0)) == 2 and str(r.get("fasa", "")) == "TERUS":
				ada_wp = true
		var akhir: Dictionary = bot_nav.laporan[bot_nav.laporan.size() - 1] if not bot_nav.laporan.is_empty() else {}
		ada_clear = str(akhir.get("sumber", "")) == pasangan[1] and int(akhir.get("wp", -1)) == 0
		if not (tiba and ada_wp and ada_clear):
			nav_ok = false
			print("  gagal nav ", pasangan[1], " laporan=", bot_nav.laporan)
	_semak(nav_ok, "H9: nav energi, smelter dan pulih rekod waypoint/fasa dan clear")

	# Paksa modul dan reset Auto bila Debug OFF.
	bm.debug_bot = true
	bm.set_modul_paksa("energi")
	var paksa_ok: bool = bm._pilih_state() == "energi" and bm._modul_paksa_aktif() == "energi" and bm._state_bot == "energi"
	bm.set_debug_bot(false)
	var reset_ok: bool = str(bm._modul_paksa) == "auto" and bm._modul_paksa_aktif() == "" and bm._pilih_state() != "energi"
	bm.set_modul_paksa("hunger")
	_semak(paksa_ok and reset_ok and str(bm._modul_paksa) == "auto",
		"H10: modul override paksa berjalan, Bot Debug OFF pulihkan Auto")

	# DebugPanel pemilih modul.
	NetworkManager.bot_debug_aktif = true
	NetworkManager.bot_modul_aktif = "auto"
	var panel = DebugPanelRef.new()
	add_child(panel)
	await get_tree().process_frame
	var label_items: Array = []
	for i in range(panel.pilihan_modul.item_count):
		label_items.append(panel.pilihan_modul.get_item_text(i))
	var idx_energi := label_items.find("Energi")
	var idx_over := label_items.find("Overweight")
	panel._pilih_modul(idx_energi if idx_energi >= 0 else 0)
	var pilih_ok: bool = NetworkManager.bot_modul_aktif == "energi" and panel._modul_terpilih() == "energi"
	NetworkManager.set_bot_debug(false)
	panel.sync_dari_network()
	var reset_panel_ok: bool = NetworkManager.bot_modul_aktif == "auto" and panel.pilihan_modul.selected == 0
	_semak(label_items == ["Auto", "Mine", "Energi", "Craft", "Storage", "Pulih", "Hunger", "Thirsty", "Overweight"]
		and idx_over >= 0 and pilih_ok and reset_panel_ok,
		"H11: pemilih modul DebugPanel lengkap, hantar pilihan, OFF reset Auto")

	# Bot Path OFF clear overlay + panel.
	NetworkManager.bot_path_aktif = true
	NetworkManager.bot_path_update.emit(data_panel)
	await get_tree().process_frame
	var on_ok: bool = overlay.hud_panel.visible and not overlay._data.is_empty()
	NetworkManager.set_bot_path(false)
	await get_tree().process_frame
	var off_ok: bool = (not overlay.hud_panel.visible and overlay._data.is_empty()
		and not bool(overlay.teks_panel().get("visible", true))
		and NetworkManager.bot_path_terakhir.is_empty())
	NetworkManager.bot_path_update.emit(data_panel)
	var off_ignore_ok: bool = overlay._data.is_empty() and not overlay.hud_panel.visible
	NetworkManager.set_bot_path(true)
	NetworkManager.bot_path_aktif = true
	NetworkManager.bot_path_update.emit(data_panel)
	await get_tree().process_frame
	var on_again: bool = overlay.hud_panel.visible and not overlay._data.is_empty()
	_semak(on_ok and off_ok and off_ignore_ok and on_again,
		"H12: Bot Path OFF clear panel dan semua data overlay, ON semula papar semula")

	# Off server state clear juga (debug_state bot_path false).
	NetworkManager.bot_path_update.emit(data_panel)
	NetworkManager.bot_path_aktif = false
	overlay._on_debug_state({"bot_path": false})
	var off_state_ok: bool = overlay._data.is_empty() and not overlay.hud_panel.visible
	NetworkManager.bot_path_aktif = true
	NetworkManager.bot_path_update.emit(data_panel)
	_semak(off_state_ok, "H13: debug_state Bot Path OFF clear overlay dan panel")

	panel.queue_free()
	pemain.queue_free()
	bm.free()
	host.queue_free()
	grid.queue_free()
	nav_u.queue_free()
	bot_nav.queue_free()
	overlay.queue_free()
	await get_tree().process_frame
	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
