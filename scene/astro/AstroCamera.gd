extends Camera2D
class_name AstroCamera

# ==========================================================
# EXPORTS (BOLEH LARAS DI INSPECTOR CAMERA2D)
# ==========================================================
@export_group("Had Jarak Zoom Mobile")
@export var min_zoom: float = 0.5            # Jarak paling jauh (Zoom Out)
@export var max_zoom: float = 3.0            # Jarak paling dekat (Zoom In)

@export_group("Sensitiviti Cubitan Jari")
@export var zoom_sensitivity: float = 0.003  # Kecekapan cubitan jari (Makin tinggi makin laju)

@export_group("Zoom Scroll Mouse")
@export var zoom_scroll_step: float = 0.1    # Perubahan zoom setiap tatal wheel (0.1 = 10%)

@export_group("Tetapan Permulaan")
@export var zoom_awal: float = 1.0           # Tahap zoom asal kamera apabila game bermula

@export_group("Kestabilan Piksel")
## Bundarkan pusat kamera ke grid piksel skrin supaya tile dan objek dunia
## tidak bergetar (subpixel) semasa pemain bergerak. Pemain kekal bergerak
## secara berterusan di atas kamera yang stabil.
@export var snap_piksel: bool = true


# ==========================================================
# VARIABLES INTERNAL
# ==========================================================
var touches: Dictionary = {}
var pinch_mode: bool = false
var last_pinch_distance: float = 0.0
var parent_astro: CharacterBody2D
## Offset sementara yang dikenakan pada sprite pemain supaya visual pemain
## duduk tepat pada grid piksel kamera (fizik/collision kekal pecahan).
var _offset_visual: Vector2 = Vector2.ZERO
const NOD_VISUAL: Array[String] = ["SpriteBase", "SpriteAngkasa"]

func _ready() -> void:
	parent_astro = get_parent() as CharacterBody2D
	
	# Tetapkan tahap zoom awal kamera dari Inspector
	zoom = Vector2(zoom_awal, zoom_awal)
	if snap_piksel:
		# Kamera tidak ikut fizik parent secara terus; skrip ini yang meletakkan
		# pusat kamera yang sudah di-snap setiap bingkai render.
		top_level = true
		process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
		set_process(true)
		_kemas_kini_snap()

## Posisi kamera yang di-snap ke grid piksel skrin. Pada zoom 1 ini ialah
## grid piksel dunia (nilai integer); pada zoom pecahan, langkah dunia
## ditukar supaya satu langkah = satu piksel skrin.
func posisi_snap(sasaran: Vector2) -> Vector2:
	if not snap_piksel:
		return sasaran
	var z: float = maxf(absf(zoom.x), 0.0001)
	var langkah: float = 1.0 / z
	return Vector2(snappedf(sasaran.x, langkah), snappedf(sasaran.y, langkah))

func _process(_delta: float) -> void:
	if snap_piksel:
		_kemas_kini_snap()

func _kemas_kini_snap() -> void:
	if not snap_piksel or parent_astro == null or not is_instance_valid(parent_astro):
		return
	# Kamera pemain jauh dibuang; pemain tempatan sahaja yang perlu snap.
	if not parent_astro.get_meta("local", true):
		return
	var pos_pemain: Vector2 = parent_astro.global_position
	var pos_kamera: Vector2 = posisi_snap(pos_pemain)
	global_position = pos_kamera
	# Sprite pemain di-snap ke grid piksel yang sama dengan kamera supaya ia
	# tidak bergetar ±0.5 px berbanding kamera semasa bergerak. Hanya visual
	# dialihkan; posisi fizik/collision pemain tidak diubah.
	_kenakan_offset_visual(pos_kamera - pos_pemain)
	# Pastikan transform kanvas guna posisi snap pada bingkai semasa, bukan
	# menunggu proses dalaman Camera2D pada bingkai berikutnya.
	if is_current():
		force_update_scroll()

func _kenakan_offset_visual(offset: Vector2) -> void:
	_offset_visual = offset
	for nama in NOD_VISUAL:
		var nod := parent_astro.get_node_or_null(nama) as Node2D
		if nod != null:
			nod.position = offset

# Sentuhan boleh "tersangkut" bila SceneTree dipause (menu) atau tetingkap
# hilang fokus: event lepas jari tidak sampai ke kamera, jadi index lama kekal
# dalam `touches`. Jari baharu kemudian disangka jari kedua (pinch palsu) dan
# bila index hantu bertambah, pinch sebenar pula tersekat. Kosongkan state.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED:
			_kosongkan_sentuhan()

func _kosongkan_sentuhan() -> void:
	touches.clear()
	pinch_mode = false
	last_pinch_distance = 0.0

# Cubitan dua jari bermula: batalkan joystick/click-to-move dalam state machine
# supaya player tidak bergerak semasa zoom in / zoom out.
func _mula_cubit() -> void:
	if pinch_mode:
		return
	pinch_mode = true
	last_pinch_distance = 0.0
	if parent_astro:
		var sm = parent_astro.get_node_or_null("StateMachine")
		if sm != null and sm.has_method("batal_kawalan_sentuh"):
			sm.batal_kawalan_sentuh()

func _input(event: InputEvent) -> void:
	# Pastikan hanya player tempatan sahaja yang boleh kawal kamera zoom
	if not parent_astro or not parent_astro.get_meta("local", false):
		return

	# DETECT SENTUHAN JARI
	if event is InputEventScreenTouch:
		# Sentuhan yang dibatalkan sistem (touchcancel pelayar) mesti dibuang,
		# kalau tidak index itu kekal sebagai "jari" selama-lamanya.
		if event.pressed and not event.canceled:
			touches[event.index] = event.position
			if touches.size() >= 2:
				_mula_cubit()
		else:
			touches.erase(event.index)
			if touches.size() < 2:
				last_pinch_distance = 0.0
			if touches.is_empty():
				pinch_mode = false

		# Semasa cubit, telan semua sentuhan supaya joystick tidak terima event.
		if pinch_mode:
			get_viewport().set_input_as_handled()

	# DETECT HERETAN JARI (PINCH)
	if event is InputEventScreenDrag:
		# Abaikan drag untuk jari yang tiada rekod tekan (jari hantu).
		if not touches.has(event.index):
			return
		touches[event.index] = event.position

		# Jika ada 2 jari serentak pada skrin, aktifkan Pinch Zoom
		if touches.size() >= 2:
			_mula_cubit()
			_handle_pinch()

		# Selagi cubit aktif (termasuk selepas satu jari diangkat), zoom tidak
		# boleh menggerakkan player: telan event drag.
		if pinch_mode:
			get_viewport().set_input_as_handled()

	# DETECT SCROLL WHEEL MOUSE (ZOOM DESKTOP)
	if event is InputEventMouseButton and event.pressed:
		if _mouse_di_atas_ui():
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_handle_scroll_zoom(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_handle_scroll_zoom(-1.0)

func _handle_scroll_zoom(arah: float) -> void:
	var new_zoom: float = zoom.x * (1.0 + arah * zoom_scroll_step)
	new_zoom = clamp(new_zoom, min_zoom, max_zoom)
	zoom = Vector2(new_zoom, new_zoom)

func _mouse_di_atas_ui() -> bool:
	# Jangan zoom bila kursor berada di atas butang/panel HUD
	var kawalan: Control = get_viewport().gui_get_hovered_control()
	return kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE

func _handle_pinch() -> void:
	var v: Array = touches.values()
	if v.size() < 2:
		return

	var p1: Vector2 = v[0]
	var p2: Vector2 = v[1]

	# Kira jarak antara dua jari
	var dist: float = p1.distance_to(p2)

	if last_pinch_distance == 0.0:
		last_pinch_distance = dist
		return

	# Hitung perbezaan jarak cubitan
	var diff: float = dist - last_pinch_distance

	# Laksanakan perubahan nilai zoom pada kamera
	var new_zoom: float = zoom.x + diff * zoom_sensitivity
	new_zoom = clamp(new_zoom, min_zoom, max_zoom)

	zoom = Vector2(new_zoom, new_zoom)
	last_pinch_distance = dist

# ==========================================================
# GONCANGAN KAMERA (SENGATAN LEBAN)
# ==========================================================
# Offset kamera digoncang sedikit setiap kali pemain disengat.
var _tween_goncang: Tween = null

func goncang(kekuatan: float = 3.0, tempoh: float = 0.22) -> void:
	if _tween_goncang != null and _tween_goncang.is_valid():
		_tween_goncang.kill()
	_tween_goncang = create_tween()
	var langkah: int = 5
	var setiap: float = tempoh / float(langkah + 1)
	for i in langkah:
		var baki: float = kekuatan * (1.0 - float(i) / float(langkah))
		_tween_goncang.tween_property(self, "offset", Vector2(randf_range(-baki, baki), randf_range(-baki, baki)), setiap)
	_tween_goncang.tween_property(self, "offset", Vector2.ZERO, setiap)
