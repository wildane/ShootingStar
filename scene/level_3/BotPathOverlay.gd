extends Node2D

## Paparan debug Bot Path dalam ruang dunia (bukan F3). Melukis garis waypoint,
## titik pusat sel, titik luar/tengah/dalam pintu dan label fasa semasa.
## Terasing daripada logik bot: hanya membaca data debug dari NetworkManager.

const WARNA_LALUAN := Color(0.35, 0.95, 1.0, 0.9)
const WARNA_SEL := Color(1.0, 0.9, 0.3, 0.9)
const WARNA_PINTU_LUAR := Color(1.0, 0.45, 0.45, 1.0)
const WARNA_PINTU_TENGAH := Color(1.0, 0.95, 0.35, 1.0)
const WARNA_PINTU_DALAM := Color(0.45, 1.0, 0.55, 1.0)
const WARNA_TEKS := Color(1.0, 1.0, 1.0, 0.95)

const WARNA_GRID := {
	"0": Color(0.20, 0.85, 0.80, 0.16),
	"1": Color(0.38, 0.42, 0.48, 0.55),
	"2": Color(0.58, 0.36, 0.95, 0.60),
	"3": Color(1.00, 0.85, 0.20, 0.75),
	"4": Color(0.10, 0.16, 0.30, 0.45),
	"5": Color(1.00, 0.45, 0.20, 0.75),
	"6": Color(0.80, 0.22, 0.22, 0.60),
}

const LABEL_GRID: Array = [
	["0", "Boleh lalu"],
	["1", "Batu asteroid"],
	["2", "Dinding"],
	["3", "Pintu"],
	["4", "Tiada floor"],
	["5", "Halangan dinamik"],
	["6", "Halangan lain"],
	[".", "Luar asteroid"],
]

class HudDebug extends Control:
	## Nisbah saiz mockup 720 px yang diluluskan Wildan.
	const LEBAR_MOCKUP := 720.0
	const PANEL_SIZE := Vector2(292.0, 210.0)
	const LEGEND_SIZE := Vector2(204.0, 196.0)
	const MARGIN := 24.0
	const JARAK_BAWAH_LEGEND := 6.0
	const BIL_ITEM_LEGEND := 11
	const WARNA_GRID_HUD := {
		"0": Color(0.20, 0.85, 0.80, 0.16),
		"1": Color(0.38, 0.42, 0.48, 0.55),
		"2": Color(0.58, 0.36, 0.95, 0.60),
		"3": Color(1.00, 0.85, 0.20, 0.75),
		"4": Color(0.10, 0.16, 0.30, 0.45),
		"5": Color(1.00, 0.45, 0.20, 0.75),
		"6": Color(0.80, 0.22, 0.22, 0.60),
	}
	const LABEL_GRID_HUD: Array = [
		["0", "Boleh lalu"], ["1", "Batu asteroid"], ["2", "Dinding"], ["3", "Pintu"],
		["4", "Tiada floor"], ["5", "Halangan dinamik"], ["6", "Halangan lain"], [".", "Luar asteroid"],
	]
	const WARNA_LALUAN_HUD := Color(0.35, 0.95, 1.0, 0.9)
	const WARNA_SEL_HUD := Color(1.0, 0.9, 0.3, 0.9)
	const WARNA_PINTU_LUAR_HUD := Color(1.0, 0.45, 0.45, 1.0)
	const WARNA_PINTU_TENGAH_HUD := Color(1.0, 0.95, 0.35, 1.0)
	const WARNA_PINTU_DALAM_HUD := Color(0.45, 1.0, 0.55, 1.0)
	var data: Dictionary = {}
	var bot_path_on: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func skala() -> float:
		var s: float = size.x / LEBAR_MOCKUP
		return s if s > 0.0 else 1.0

	func saiz_panel() -> Vector2:
		return PANEL_SIZE * skala()

	func saiz_legend() -> Vector2:
		return LEGEND_SIZE * skala()

	func margin_skala() -> float:
		return float(MARGIN) * skala()

	func bilangan_item_legend() -> int:
		return BIL_ITEM_LEGEND

	func tinggi_kandungan_legend() -> float:
		# Tajuk 30 + 11 baris x 15 (baris terakhir termasuk swatch 11) + baki 6.
		return (30.0 + 10.0 * 15.0 + 11.0) * skala()

	func _saiz_fon(s: float, unit: float) -> int:
		return maxi(1, int(roundf(unit * s)))

	func _muat(font: Font, teks: String, saiz_fon: int, lebar_maks: float) -> String:
		if lebar_maks <= 0.0:
			return ""
		if font.get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon).x <= lebar_maks:
			return teks
		var el := "..."
		if font.get_string_size(el, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon).x > lebar_maks:
			return ""
		var lo := 0
		var hi := teks.length()
		while lo < hi:
			var mid: int = (lo + hi + 1) / 2
			var calon: String = teks.substr(0, mid) + el
			if font.get_string_size(calon, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz_fon).x <= lebar_maks:
				lo = mid
			else:
				hi = mid - 1
		return teks.substr(0, lo) + el

	func _draw() -> void:
		if not bot_path_on:
			return
		# Semua saiz, kedudukan dan fon ikut lebar sebenar Control (mockup 720).
		var s: float = size.x / LEBAR_MOCKUP
		if s <= 0.0:
			s = 1.0
		var x0: float = float(MARGIN) * s
		var y0: float = float(MARGIN) * s
		var lebar: float = PANEL_SIZE.x * s
		var tinggi: float = PANEL_SIZE.y * s
		var latar := Color(0.03, 0.12, 0.14, 0.86)
		var garis := Color(0.30, 0.85, 0.85, 0.85)
		var w_panel := maxf(1.0, 1.5 * s)
		draw_rect(Rect2(x0, y0, lebar, tinggi), latar, true)
		draw_rect(Rect2(x0, y0, lebar, tinggi), garis, false, w_panel)
		var f := ThemeDB.fallback_font
		var pad: float = 10.0 * s
		var lebar_dalam: float = maxf(0.0, lebar - 2.0 * pad)
		var bot := str(data.get("bot", "-"))
		if bot == "":
			bot = "-"
		# Tajuk satu baris: BOT DEBUG  PesaTheBot (tinggi baris 30/720).
		var tajuk := "BOT DEBUG"
		var y_title: float = y0 + 20.0 * s
		var fs_title: int = _saiz_fon(s, 10.0)
		var fs_nama: int = _saiz_fon(s, 16.0)
		var tajuk_penuh: String = _muat(f, tajuk, fs_title, lebar_dalam)
		draw_string(f, Vector2(x0 + pad, y_title), tajuk_penuh, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_title, Color(0.65, 0.93, 0.95))
		var x_nama: float = x0 + pad + f.get_string_size(tajuk_penuh, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_title).x + 12.0 * s
		var w_nama: float = maxf(0.0, (x0 + lebar - pad) - x_nama)
		if w_nama > 0.0:
			draw_string(f, Vector2(x_nama, y_title), _muat(f, bot, fs_nama, w_nama), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_nama, Color(1, 1, 1))
		var modul := str(data.get("modul", data.get("fasa_bot", "-"))).to_lower()
		if modul == "":
			modul = "-"
		var fasa := str(data.get("fasa", ""))
		if fasa == "":
			fasa = str(data.get("pintu_arah", ""))
		var modul_teks := modul.to_upper()
		if fasa != "" and fasa != "-":
			modul_teks += " > " + fasa.to_upper()
		# MODULE/STATE (tinggi baris 34/720).
		var y_label: float = y0 + 47.0 * s
		var y_nilai: float = y0 + 62.0 * s
		var fs_label: int = _saiz_fon(s, 8.0)
		var fs_modul: int = _saiz_fon(s, 15.0)
		var fs_state: int = _saiz_fon(s, 12.0)
		var x_state: float = x0 + lebar - 120.0 * s
		var w_modul: float = maxf(0.0, x_state - 8.0 * s - (x0 + pad))
		var w_state: float = maxf(0.0, (x0 + lebar - pad) - x_state)
		draw_string(f, Vector2(x0 + pad, y_label), "MODULE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_label, Color(0.6, 0.8, 0.82))
		draw_string(f, Vector2(x0 + pad, y_nilai), _muat(f, modul_teks, fs_modul, w_modul), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_modul, Color(1.0, 0.9, 0.3))
		draw_string(f, Vector2(x_state, y_label), "STATE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_label, Color(0.6, 0.8, 0.82))
		draw_string(f, Vector2(x_state, y_nilai), _muat(f, modul, fs_state, w_state), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_state, Color(0.85, 0.98, 0.98))
		# Baris Target (tinggi 18/720).
		var target := str(data.get("target", "-"))
		var pos_t = data.get("pos", [])
		var pos_teks := "-"
		if typeof(pos_t) == TYPE_ARRAY and (pos_t as Array).size() >= 2:
			pos_teks = "%d, %d" % [int(float(pos_t[0])), int(float(pos_t[1]))]
		var fs_target: int = _saiz_fon(s, 10.0)
		draw_string(f, Vector2(x0 + pad, y0 + 84.0 * s), _muat(f, "Target: %s" % target, fs_target, lebar_dalam), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_target, Color(0.92, 0.98, 0.98))
		# Baris Pos/Fasa/Pintu (tinggi 18/720): lajur dikira supaya tiada bertindih.
		var pintu_arah := str(data.get("pintu_arah", ""))
		if pintu_arah == "":
			pintu_arah = "-"
		var fasa_teks: String = fasa if fasa != "" else "-"
		var y_pos: float = y0 + 102.0 * s
		var fs_pos_label: int = _saiz_fon(s, 9.0)
		var fs_pos_nilai: int = _saiz_fon(s, 10.0)
		var label_pos := "Pos"
		var label_fasa := "Fasa"
		var label_pintu := "Pintu"
		var w_label_pos: float = f.get_string_size(label_pos, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label).x
		var w_label_fasa: float = f.get_string_size(label_fasa, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label).x
		var w_label_pintu: float = f.get_string_size(label_pintu, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label).x
		var gap_pos: float = 4.0 * s
		var sisa_pos: float = maxf(0.0, lebar_dalam - w_label_pos - w_label_fasa - w_label_pintu - gap_pos * 5.0)
		var w_nilai_pos: float = sisa_pos * 0.30
		var w_nilai_fasa: float = sisa_pos * 0.26
		var w_nilai_pintu: float = maxf(0.0, sisa_pos - w_nilai_pos - w_nilai_fasa)
		var cx: float = x0 + pad
		draw_string(f, Vector2(cx, y_pos), label_pos, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label, Color(0.92, 0.98, 0.98))
		cx += w_label_pos + gap_pos
		draw_string(f, Vector2(cx, y_pos), _muat(f, pos_teks, fs_pos_nilai, w_nilai_pos), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_nilai, Color(0.92, 0.98, 0.98))
		cx += w_nilai_pos + gap_pos
		draw_string(f, Vector2(cx, y_pos), label_fasa, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label, Color(0.92, 0.98, 0.98))
		cx += w_label_fasa + gap_pos
		draw_string(f, Vector2(cx, y_pos), _muat(f, fasa_teks, fs_pos_nilai, w_nilai_fasa), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_nilai, Color(0.92, 0.98, 0.98))
		cx += w_nilai_fasa + gap_pos
		draw_string(f, Vector2(cx, y_pos), label_pintu, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_label, Color(0.92, 0.98, 0.98))
		cx += w_label_pintu + gap_pos
		draw_string(f, Vector2(cx, y_pos), _muat(f, pintu_arah, fs_pos_nilai, w_nilai_pintu), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_pos_nilai, Color(0.92, 0.98, 0.98))
		# Lima bar vital nipis, baris 14/720; TOOL di bawah tanpa bar.
		var vital: Dictionary = data.get("vital", {}) if typeof(data.get("vital", {})) == TYPE_DICTIONARY else {}
		var baris := [
			["HP", float(vital.get("hp", 0)), float(vital.get("max_hp", 100)), Color(1.0, 0.30, 0.30)],
			["ENERGY", float(vital.get("energy", 0)), float(vital.get("max_energy", 100)), Color(1.0, 0.85, 0.20)],
			["HUNGER", float(vital.get("hunger", 0)), float(vital.get("max_hunger", 100)), Color(1.0, 0.55, 0.15)],
			["THIRSTY", float(vital.get("thirsty", 0)), float(vital.get("max_thirsty", 100)), Color(0.25, 0.65, 1.0)],
			["OXYGEN", float(vital.get("oxygen", 0)), float(vital.get("max_oxygen", 100)), Color(0.2, 0.95, 0.95)],
		]
		var y: float = y0 + 112.0 * s
		var bx: float = x0 + 72.0 * s
		var bw: float = maxf(0.0, lebar - 151.0 * s)
		var bar_h: float = 8.0 * s
		var fs_vital: int = _saiz_fon(s, 8.0)
		var w_label_vital: float = maxf(0.0, bx - (x0 + pad) - 4.0 * s)
		var nilai_x: float = bx + bw + 7.0 * s
		var w_nilai_vital: float = maxf(0.0, (x0 + lebar - pad) - nilai_x)
		for b in baris:
			var nama := str(b[0])
			var nilai := float(b[1])
			var maks := float(b[2])
			var warna: Color = b[3]
			var y_teks: float = y + 8.0 * s
			draw_string(f, Vector2(x0 + pad, y_teks), _muat(f, nama, fs_vital, w_label_vital), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_vital, Color(0.78, 0.9, 0.9))
			draw_rect(Rect2(bx, y, bw, bar_h), Color(0.12, 0.16, 0.18, 0.9), true)
			var nisbah: float = 0.0 if maks <= 0.0 else clampf(nilai / maks, 0.0, 1.0)
			if nisbah > 0.0:
				draw_rect(Rect2(bx, y, bw * nisbah, bar_h), warna, true)
			var teks_nilai := ("%d/%d" % [int(nilai), int(maks)]) if maks > 0.0 else "-"
			draw_string(f, Vector2(nilai_x, y_teks), _muat(f, teks_nilai, fs_vital, w_nilai_vital), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_vital, Color(0.95, 0.98, 0.98))
			y += 14.0 * s
		var tool := float(vital.get("tool", 0))
		var tool_maks := float(vital.get("tool_max", 0))
		var teks_tool := ("%d/%d" % [int(tool), int(tool_maks)]) if tool_maks > 0.0 else "-"
		var y_tool: float = y0 + 193.0 * s
		draw_string(f, Vector2(x0 + pad, y_tool), _muat(f, "TOOL", fs_vital, w_label_vital), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_vital, Color(0.78, 0.9, 0.9))
		draw_string(f, Vector2(bx, y_tool), _muat(f, teks_tool, fs_vital, maxf(0.0, (x0 + lebar - pad) - bx)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_vital, Color(0.95, 0.98, 0.98))
		# Legend navigasi 204 x 196 di bawah kiri, jarak bawah 6/720.
		var lx: float = x0
		var lw: float = LEGEND_SIZE.x * s
		var lh: float = LEGEND_SIZE.y * s
		var ly: float = size.y - lh - JARAK_BAWAH_LEGEND * s
		draw_rect(Rect2(lx, ly, lw, lh), Color(0.03, 0.10, 0.12, 0.82), true)
		draw_rect(Rect2(lx, ly, lw, lh), Color(0.25, 0.65, 0.65, 0.8), false, maxf(1.0, 1.0 * s))
		var fs_leg_title: int = _saiz_fon(s, 9.0)
		var fs_leg_item: int = _saiz_fon(s, 8.0)
		var swatch: float = 11.0 * s
		var l_pad: float = 10.0 * s
		var teks_x: float = lx + 29.0 * s
		var teks_w: float = maxf(0.0, lw - 29.0 * s - l_pad)
		draw_string(f, Vector2(lx + l_pad, ly + 19.0 * s), _muat(f, "LEGEND NAVIGASI", fs_leg_title, maxf(0.0, lw - 2.0 * l_pad)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_leg_title, Color(0.7, 0.95, 0.95))
		var row_y: float = ly + 30.0 * s
		for item in LABEL_GRID_HUD:
			var kod := str(item[0])
			var w: Color = WARNA_GRID_HUD.get(kod, Color(0.5, 0.5, 0.5, 0.5))
			draw_rect(Rect2(lx + l_pad, row_y, swatch, swatch), w, true)
			draw_rect(Rect2(lx + l_pad, row_y, swatch, swatch), Color(1, 1, 1, 0.35), false, maxf(1.0, 1.0 * s))
			draw_string(f, Vector2(teks_x, row_y + 9.0 * s), _muat(f, str(item[1]), fs_leg_item, teks_w), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_leg_item, Color(0.9, 0.96, 0.96))
			row_y += 15.0 * s
		draw_line(Vector2(lx + 10.0 * s, row_y + 5.5 * s), Vector2(lx + 21.0 * s, row_y + 5.5 * s), WARNA_LALUAN_HUD, maxf(1.0, 2.0 * s), true)
		draw_string(f, Vector2(teks_x, row_y + 9.0 * s), _muat(f, "Laluan waypoint", fs_leg_item, teks_w), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_leg_item, Color(0.9, 0.96, 0.96))
		row_y += 15.0 * s
		var px0: float = lx + 11.0 * s
		var py0: float = row_y + 1.0 * s
		var px1: float = lx + 20.0 * s
		var py1: float = row_y + 10.0 * s
		var w_sel: float = maxf(1.0, 1.5 * s)
		draw_line(Vector2(px0, py0), Vector2(px1, py0), WARNA_SEL_HUD, w_sel, true)
		draw_line(Vector2(px1, py0), Vector2(px1, py1), WARNA_SEL_HUD, w_sel, true)
		draw_line(Vector2(px1, py1), Vector2(px0, py1), WARNA_SEL_HUD, w_sel, true)
		draw_line(Vector2(px0, py1), Vector2(px0, py0), WARNA_SEL_HUD, w_sel, true)
		draw_string(f, Vector2(teks_x, row_y + 9.0 * s), _muat(f, "Pusat sel", fs_leg_item, teks_w), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_leg_item, Color(0.9, 0.96, 0.96))
		row_y += 15.0 * s
		var rad: float = maxf(0.5, 2.2 * s)
		draw_circle(Vector2(lx + 13.5 * s, row_y + 5.5 * s), rad, WARNA_PINTU_LUAR_HUD)
		draw_circle(Vector2(lx + 19.5 * s, row_y + 5.5 * s), rad, WARNA_PINTU_TENGAH_HUD)
		draw_circle(Vector2(lx + 25.5 * s, row_y + 5.5 * s), rad, WARNA_PINTU_DALAM_HUD)
		draw_string(f, Vector2(teks_x, row_y + 9.0 * s), _muat(f, "Pintu L/T/D", fs_leg_item, teks_w), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_leg_item, Color(0.9, 0.96, 0.96))

var _data: Dictionary = {}
var hud_panel: HudDebug = null
var _hud_layer: CanvasLayer = null

func _ready() -> void:
	add_to_group("BotPathOverlay")
	z_index = 4096
	z_as_relative = false
	_bina_hud()
	if not NetworkManager.bot_path_update.is_connected(_on_bot_path):
		NetworkManager.bot_path_update.connect(_on_bot_path)
	if not NetworkManager.debug_state_update.is_connected(_on_debug_state):
		NetworkManager.debug_state_update.connect(_on_debug_state)
	if not NetworkManager.debug_modul_server_update.is_connected(_on_debug_modul):
		NetworkManager.debug_modul_server_update.connect(_on_debug_modul)
	if NetworkManager.bot_path_aktif and not NetworkManager.bot_path_terakhir.is_empty():
		_data = NetworkManager.bot_path_terakhir
	_sync_hud()

func _bina_hud() -> void:
	if hud_panel != null and is_instance_valid(hud_panel):
		return
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "LayerHudDebugBot"
	_hud_layer.layer = 60
	add_child(_hud_layer)
	hud_panel = HudDebug.new()
	hud_panel.name = "HudDebugBot"
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(hud_panel)
	hud_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _sync_hud() -> void:
	if hud_panel == null or not is_instance_valid(hud_panel):
		return
	var aktif: bool = NetworkManager.bot_path_aktif
	hud_panel.bot_path_on = aktif
	hud_panel.visible = aktif
	hud_panel.data = _data
	hud_panel.queue_redraw()

func teks_panel() -> Dictionary:
	var vital: Dictionary = _data.get("vital", {}) if typeof(_data.get("vital", {})) == TYPE_DICTIONARY else {}
	var modul := str(_data.get("modul", _data.get("fasa_bot", ""))).to_lower()
	var fasa := str(_data.get("fasa", ""))
	if fasa == "":
		fasa = str(_data.get("pintu_arah", ""))
	return {
		"visible": hud_panel != null and is_instance_valid(hud_panel) and hud_panel.visible,
		"bot": str(_data.get("bot", "")),
		"modul": modul,
		"fasa": fasa,
		"target": str(_data.get("target", "")),
		"pos": _data.get("pos", []),
		"vital": vital,
		"grid": _data.get("grid", {}),
		"saiz_panel": hud_panel.saiz_panel() if hud_panel != null and is_instance_valid(hud_panel) else HudDebug.PANEL_SIZE,
		"saiz_legend": hud_panel.saiz_legend() if hud_panel != null and is_instance_valid(hud_panel) else HudDebug.LEGEND_SIZE,
		"mouse_filter": int(hud_panel.mouse_filter) if hud_panel != null and is_instance_valid(hud_panel) else -1,
	}

func _process(_delta: float) -> void:
	if hud_panel == null or not is_instance_valid(hud_panel):
		return
	if hud_panel.visible != NetworkManager.bot_path_aktif:
		_sync_hud()

func _exit_tree() -> void:
	if NetworkManager.bot_path_update.is_connected(_on_bot_path):
		NetworkManager.bot_path_update.disconnect(_on_bot_path)
	if NetworkManager.debug_state_update.is_connected(_on_debug_state):
		NetworkManager.debug_state_update.disconnect(_on_debug_state)
	if NetworkManager.debug_modul_server_update.is_connected(_on_debug_modul):
		NetworkManager.debug_modul_server_update.disconnect(_on_debug_modul)

func _on_bot_path(data) -> void:
	if not NetworkManager.bot_path_aktif or typeof(data) != TYPE_DICTIONARY:
		_data = {}
	else:
		_data = data
	_sync_hud()
	queue_redraw()

func _on_debug_state(state) -> void:
	if not NetworkManager.bot_path_aktif:
		_data = {}
	_sync_hud()
	queue_redraw()

func _on_debug_modul(_modul) -> void:
	if hud_panel != null and is_instance_valid(hud_panel):
		hud_panel.queue_redraw()

func _titik(raw) -> Vector2:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var a: Array = raw
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.INF

func _lukis_grid() -> void:
	if typeof(_data.get("grid", null)) != TYPE_DICTIONARY:
		return
	var g: Dictionary = _data["grid"]
	var rows = g.get("rows", [])
	if typeof(rows) != TYPE_ARRAY:
		return
	var r: int = int(g.get("r", 0))
	var tile: float = float(g.get("tile", 16.0))
	if r <= 0 or r > 24 or tile <= 0.0 or tile > 64.0:
		return
	var cx: float = float(g.get("cx", 0))
	var cy: float = float(g.get("cy", 0))
	var ox: float = (cx - r) * tile
	var oy: float = (cy - r) * tile
	var had: int = 2 * r + 1
	for iy in range(mini((rows as Array).size(), had)):
		var baris := str(rows[iy])
		for ix in range(mini(baris.length(), had)):
			var ch := baris[ix]
			if ch == ".":
				continue
			var w: Color = WARNA_GRID.get(ch, WARNA_GRID["6"])
			draw_rect(Rect2(ox + ix * tile, oy + iy * tile, tile - 1.0, tile - 1.0), w, true)

func _draw() -> void:
	if not NetworkManager.bot_path_aktif or _data.is_empty():
		return
	_lukis_grid()
	var wp_mentah = _data.get("waypoint", [])
	var wp: Array[Vector2] = []
	if typeof(wp_mentah) == TYPE_ARRAY:
		for raw in wp_mentah:
			var p := _titik(raw)
			if p.is_finite():
				wp.append(p)
	# Garis laluan (waypoint bersambung) + arah.
	for i in range(1, wp.size()):
		draw_line(wp[i - 1], wp[i], WARNA_LALUAN, 2.0, true)
	for i in range(wp.size()):
		var p: Vector2 = wp[i]
		draw_circle(p, 3.0, WARNA_LALUAN)
		if i + 1 < wp.size():
			var arah := (wp[i + 1] - p)
			if arah.length() > 4.0:
				var n := arah.normalized()
				var hujung := p + n * minf(10.0, arah.length() * 0.5)
				draw_line(p, hujung, WARNA_LALUAN, 2.0, true)
				draw_circle(hujung, 2.0, WARNA_LALUAN)
	# Titik pusat sel (empat penjuru kecil supaya beza dari waypoint).
	var sel_mentah = _data.get("sel", [])
	if typeof(sel_mentah) == TYPE_ARRAY:
		for raw in sel_mentah:
			var c := _titik(raw)
			if not c.is_finite():
				continue
			var r := 4.0
			draw_line(c + Vector2(-r, -r), c + Vector2(r, -r), WARNA_SEL, 1.5, true)
			draw_line(c + Vector2(r, -r), c + Vector2(r, r), WARNA_SEL, 1.5, true)
			draw_line(c + Vector2(r, r), c + Vector2(-r, r), WARNA_SEL, 1.5, true)
			draw_line(c + Vector2(-r, r), c + Vector2(-r, -r), WARNA_SEL, 1.5, true)
	# Titik pintu luar / tengah / dalam.
	var pintu = _data.get("pintu", {})
	if typeof(pintu) == TYPE_DICTIONARY:
		var pm: Dictionary = pintu
		var luar := _titik(pm.get("luar", []))
		var tengah := _titik(pm.get("tengah", []))
		var dalam := _titik(pm.get("dalam", []))
		if luar.is_finite() and tengah.is_finite():
			draw_line(luar, tengah, WARNA_PINTU_TENGAH, 2.0, true)
		if tengah.is_finite() and dalam.is_finite():
			draw_line(tengah, dalam, WARNA_PINTU_TENGAH, 2.0, true)
		if luar.is_finite():
			draw_circle(luar, 5.0, WARNA_PINTU_LUAR)
		if tengah.is_finite():
			draw_circle(tengah, 5.0, WARNA_PINTU_TENGAH)
		if dalam.is_finite():
			draw_circle(dalam, 5.0, WARNA_PINTU_DALAM)
	# Label fasa semasa di atas waypoint terakhir (atau tengah pintu).
	var anchor := Vector2.ZERO
	var ada_anchor := false
	if not wp.is_empty():
		anchor = wp[wp.size() - 1]
		ada_anchor = true
	elif typeof(pintu) == TYPE_DICTIONARY:
		var pt := _titik((pintu as Dictionary).get("tengah", []))
		if pt.is_finite():
			anchor = pt
			ada_anchor = true
	if ada_anchor:
		var fasa := str(_data.get("fasa", ""))
		if fasa == "":
			fasa = str(_data.get("fasa_bot", ""))
		var teks := "BOT %s" % fasa
		var font := ThemeDB.fallback_font
		var saiz := 12
		var ukuran := font.get_string_size(teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz)
		var kotak := Rect2(anchor + Vector2(8.0, -22.0), ukuran + Vector2(8.0, 4.0))
		draw_rect(kotak, Color(0.02, 0.06, 0.1, 0.8), true)
		draw_rect(kotak, WARNA_LALUAN, false, 1.0)
		draw_string(font, anchor + Vector2(12.0, -8.0), teks, HORIZONTAL_ALIGNMENT_LEFT, -1, saiz, WARNA_TEKS)
