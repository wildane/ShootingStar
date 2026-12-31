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

var _data: Dictionary = {}

func _ready() -> void:
	add_to_group("BotPathOverlay")
	z_index = 4096
	z_as_relative = false
	if not NetworkManager.bot_path_update.is_connected(_on_bot_path):
		NetworkManager.bot_path_update.connect(_on_bot_path)
	if not NetworkManager.debug_state_update.is_connected(_on_debug_state):
		NetworkManager.debug_state_update.connect(_on_debug_state)
	if NetworkManager.bot_path_aktif and not NetworkManager.bot_path_terakhir.is_empty():
		_data = NetworkManager.bot_path_terakhir

func _exit_tree() -> void:
	if NetworkManager.bot_path_update.is_connected(_on_bot_path):
		NetworkManager.bot_path_update.disconnect(_on_bot_path)
	if NetworkManager.debug_state_update.is_connected(_on_debug_state):
		NetworkManager.debug_state_update.disconnect(_on_debug_state)

func _on_bot_path(data) -> void:
	if not NetworkManager.bot_path_aktif or typeof(data) != TYPE_DICTIONARY:
		_data = {}
	else:
		_data = data
	queue_redraw()

func _on_debug_state(state) -> void:
	if not NetworkManager.bot_path_aktif:
		_data = {}
	queue_redraw()
	if state is Dictionary and bool((state as Dictionary).get("bot_path", true)):
		pass

func _titik(raw) -> Vector2:
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var a: Array = raw
		return Vector2(float(a[0]), float(a[1]))
	return Vector2.INF

func _draw() -> void:
	if not NetworkManager.bot_path_aktif or _data.is_empty():
		return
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
