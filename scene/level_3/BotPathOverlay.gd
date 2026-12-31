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
	## Saiz tetap mengikut mockup HUD dan legend navigasi.
	const PANEL_SIZE := Vector2(292.0, 210.0)
	const LEGEND_SIZE := Vector2(204.0, 196.0)
	const MARGIN := 24.0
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
	var bot_path_on: bool = true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func saiz_panel() -> Vector2:
		return PANEL_SIZE

	func saiz_legend() -> Vector2:
		return LEGEND_SIZE

	func _draw() -> void:
		if not bot_path_on:
			return
		var x0: float = MARGIN
		var y0: float = MARGIN
		var lebar: float = PANEL_SIZE.x
		var tinggi: float = PANEL_SIZE.y
		var latar := Color(0.03, 0.12, 0.14, 0.86)
		var garis := Color(0.30, 0.85, 0.85, 0.85)
		draw_rect(Rect2(x0, y0, lebar, tinggi), latar, true)
		draw_rect(Rect2(x0, y0, lebar, tinggi), garis, false, 1.5)
		var f := ThemeDB.fallback_font
		var bot := str(data.get("bot", "-"))
		if bot == "":
			bot = "-"
		# Tajuk satu baris: BOT DEBUG  PesaTheBot
		var tajuk := "BOT DEBUG"
		draw_string(f, Vector2(x0 + 10, y0 + 20), tajuk, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.65, 0.93, 0.95))
		var x_nama: float = x0 + 10.0 + f.get_string_size(tajuk, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
		draw_string(f, Vector2(x_nama, y0 + 20), bot, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))
		var modul := str(data.get("modul", data.get("fasa_bot", "-"))).to_lower()
		if modul == "":
			modul = "-"
		var fasa := str(data.get("fasa", ""))
		if fasa == "":
			fasa = str(data.get("pintu_arah", ""))
		var modul_teks := modul.to_upper()
		if fasa != "" and fasa != "-":
			modul_teks += " > " + fasa.to_upper()
		var y_label: float = y0 + 47.0
		var y_nilai: float = y0 + 62.0
		draw_string(f, Vector2(x0 + 10, y_label), "MODULE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.6, 0.8, 0.82))
		draw_string(f, Vector2(x0 + 10, y_nilai), modul_teks, HORIZONTAL_ALIGNMENT_LEFT, lebar - 130, 15, Color(1.0, 0.9, 0.3))
		var x_state: float = x0 + lebar - 120.0
		draw_string(f, Vector2(x_state, y_label), "STATE", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.6, 0.8, 0.82))
		draw_string(f, Vector2(x_state, y_nilai), modul, HORIZONTAL_ALIGNMENT_LEFT, lebar - 130, 13, Color(0.85, 0.98, 0.98))
		var target := str(data.get("target", "-"))
		var pos_t = data.get("pos", [])
		var pos_teks := "-"
		if typeof(pos_t) == TYPE_ARRAY and (pos_t as Array).size() >= 2:
			pos_teks = "%d, %d" % [int(float(pos_t[0])), int(float(pos_t[1]))]
		draw_string(f, Vector2(x0 + 10, y0 + 84), "Target: %s" % target, HORIZONTAL_ALIGNMENT_LEFT, lebar - 20, 10, Color(0.92, 0.98, 0.98))
		var pintu_arah := str(data.get("pintu_arah", ""))
		if pintu_arah == "":
			pintu_arah = "-"
		var fasa_teks: String = fasa if fasa != "" else "-"
		var y_pos: float = y0 + 102.0
		draw_string(f, Vector2(x0 + 10, y_pos), "Pos", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.98, 0.98))
		draw_string(f, Vector2(x0 + 50, y_pos), pos_teks, HORIZONTAL_ALIGNMENT_LEFT, 90, 9, Color(0.92, 0.98, 0.98))
		draw_string(f, Vector2(x0 + 149, y_pos), "Fasa", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.98, 0.98))
		draw_string(f, Vector2(x0 + 178, y_pos), fasa_teks, HORIZONTAL_ALIGNMENT_LEFT, 10, 9, Color(0.92, 0.98, 0.98))
		draw_string(f, Vector2(x0 + 189, y_pos), "Pintu", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.98, 0.98))
		draw_string(f, Vector2(x0 + 220, y_pos), pintu_arah, HORIZONTAL_ALIGNMENT_LEFT, lebar - 230, 9, Color(0.92, 0.98, 0.98))
		# Lima bar vital nipis, baris 14 px; TOOL di bawah tanpa bar.
		var vital: Dictionary = data.get("vital", {}) if typeof(data.get("vital", {})) == TYPE_DICTIONARY else {}
		var baris := [
			["HP", float(vital.get("hp", 0)), float(vital.get("max_hp", 100)), Color(1.0, 0.30, 0.30)],
			["ENERGY", float(vital.get("energy", 0)), float(vital.get("max_energy", 100)), Color(1.0, 0.85, 0.20)],
			["HUNGER", float(vital.get("hunger", 0)), float(vital.get("max_hunger", 100)), Color(1.0, 0.55, 0.15)],
			["THIRSTY", float(vital.get("thirsty", 0)), float(vital.get("max_thirsty", 100)), Color(0.25, 0.65, 1.0)],
			["OXYGEN", float(vital.get("oxygen", 0)), float(vital.get("max_oxygen", 100)), Color(0.2, 0.95, 0.95)],
		]
		var y: float = y0 + 112.0
		var bx: float = x0 + 72.0
		var bw: float = lebar - 151.0
		for b in baris:
			var nama := str(b[0])
			var nilai := float(b[1])
			var maks := float(b[2])
			var warna: Color = b[3]
			draw_string(f, Vector2(x0 + 10, y + 8), nama, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.78, 0.9, 0.9))
			draw_rect(Rect2(bx, y, bw, 8), Color(0.12, 0.16, 0.18, 0.9), true)
			var nisbah: float = 0.0 if maks <= 0.0 else clampf(nilai / maks, 0.0, 1.0)
			if nisbah > 0.0:
				draw_rect(Rect2(bx, y, bw * nisbah, 8), warna, true)
			var teks_nilai := ("%d/%d" % [int(nilai), int(maks)]) if maks > 0.0 else "-"
			draw_string(f, Vector2(bx + bw + 7.0, y + 8), teks_nilai, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.95, 0.98, 0.98))
			y += 14.0
		var tool := float(vital.get("tool", 0))
		var tool_maks := float(vital.get("tool_max", 0))
		var teks_tool := ("%d/%d" % [int(tool), int(tool_maks)]) if tool_maks > 0.0 else "-"
		draw_string(f, Vector2(x0 + 10, y0 + 193), "TOOL", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.78, 0.9, 0.9))
		draw_string(f, Vector2(bx, y0 + 193), teks_tool, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.95, 0.98, 0.98))
		# Legend navigasi tetap 204 x 196 di bawah kiri.
		var lx: float = MARGIN
		var ly: float = size.y - LEGEND_SIZE.y - MARGIN
		draw_rect(Rect2(lx, ly, LEGEND_SIZE.x, LEGEND_SIZE.y), Color(0.03, 0.10, 0.12, 0.82), true)
		draw_rect(Rect2(lx, ly, LEGEND_SIZE.x, LEGEND_SIZE.y), Color(0.25, 0.65, 0.65, 0.8), false, 1.0)
		draw_string(f, Vector2(lx + 10, ly + 19), "LEGEND NAVIGASI", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.7, 0.95, 0.95))
		var row_y: float = ly + 30.0
		for item in LABEL_GRID_HUD:
			var kod := str(item[0])
			var w: Color = WARNA_GRID_HUD.get(kod, Color(0.5, 0.5, 0.5, 0.5))
			draw_rect(Rect2(lx + 10.0, row_y, 11.0, 11.0), w, true)
			draw_rect(Rect2(lx + 10.0, row_y, 11.0, 11.0), Color(1, 1, 1, 0.35), false, 1.0)
			draw_string(f, Vector2(lx + 29.0, row_y + 9.0), str(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.96, 0.96))
			row_y += 15.0
		draw_line(Vector2(lx + 10.0, row_y + 5.5), Vector2(lx + 21.0, row_y + 5.5), WARNA_LALUAN_HUD, 2.0, true)
		draw_string(f, Vector2(lx + 29.0, row_y + 9.0), "Laluan waypoint", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.96, 0.96))
		row_y += 15.0
		var px0: float = lx + 11.0
		var py0: float = row_y + 1.0
		var px1: float = lx + 20.0
		var py1: float = row_y + 10.0
		draw_line(Vector2(px0, py0), Vector2(px1, py0), WARNA_SEL_HUD, 1.5, true)
		draw_line(Vector2(px1, py0), Vector2(px1, py1), WARNA_SEL_HUD, 1.5, true)
		draw_line(Vector2(px1, py1), Vector2(px0, py1), WARNA_SEL_HUD, 1.5, true)
		draw_line(Vector2(px0, py1), Vector2(px0, py0), WARNA_SEL_HUD, 1.5, true)
		draw_string(f, Vector2(lx + 29.0, row_y + 9.0), "Pusat sel", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.96, 0.96))
		row_y += 15.0
		draw_circle(Vector2(lx + 13.5, row_y + 5.5), 2.2, WARNA_PINTU_LUAR_HUD)
		draw_circle(Vector2(lx + 19.5, row_y + 5.5), 2.2, WARNA_PINTU_TENGAH_HUD)
		draw_circle(Vector2(lx + 25.5, row_y + 5.5), 2.2, WARNA_PINTU_DALAM_HUD)
		draw_string(f, Vector2(lx + 29.0, row_y + 9.0), "Pintu L/T/D", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.9, 0.96, 0.96))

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
