extends Camera2D
class_name AstroCamera

# ==========================================================
# EXPORTS (BOLEH LARAS DI INSPECTOR CAMERA2D)
# ==========================================================
@export_group("Had Jarak Zoom Mobile")
@export var min_zoom: float = 0.5            # Jarak paling jauh (Zoom Out)
@export var max_zoom: float = 4.0            # Jarak paling dekat (Zoom In)
## Had zoom khas web PC (dikunci) yang dikekalkan seperti tetapan asal.
@export var zoom_web_pc_maks: float = 1.5

@export_group("Sensitiviti Cubitan Jari")
@export var zoom_sensitivity: float = 0.003  # Kecekapan cubitan jari (Makin tinggi makin laju)

@export_group("Zoom Scroll Mouse")
@export var zoom_scroll_step: float = 0.1    # Perubahan zoom setiap tatal wheel (0.1 = 10%)

@export_group("Tetapan Permulaan")
@export var zoom_awal: float = 1.0           # Tahap zoom asal kamera apabila game bermula


# ==========================================================
# VARIABLES INTERNAL
# ==========================================================
var touches: Dictionary = {}
var pinch_mode: bool = false
var last_pinch_distance: float = 0.0
var parent_astro: CharacterBody2D
var _web_pc_kunci_zoom: bool = false
# Web/Safari: sentuhan boleh terlepas event lepas. Pelihara state kamera sama
# seperti StateMachine supaya pinch_mode/jari hantu tidak menyekat gerakan.
var _touch_device: bool = false
var _pantau_lepas_fizikal: bool = false
var _tekan_fizikal_dilihat: bool = false

func _ready() -> void:
	parent_astro = get_parent() as CharacterBody2D
	
	# Tetapkan tahap zoom awal kamera dari Inspector
	zoom = Vector2(zoom_awal, zoom_awal)
	_web_pc_kunci_zoom = OS.has_feature("web") and _web_ialah_pc()
	if _web_pc_kunci_zoom:
		# Web di PC: terus zoom masuk had web PC dan kunci.
		zoom = Vector2(zoom_web_pc_maks, zoom_web_pc_maks)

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
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false

func _tanda_tekan_fizikal() -> void:
	_pantau_lepas_fizikal = true
	_tekan_fizikal_dilihat = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## Reset sentuhan kamera jika butang fizikal sudah dilepas tetapi event lepas
## hilang (Safari/web), supaya pinch_mode tidak kekal true dan menyekat gerak.
func _semak_lepas_fizikal() -> void:
	if not _pantau_lepas_fizikal:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tekan_fizikal_dilihat = true
		return
	if not _tekan_fizikal_dilihat:
		return
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false
	if not touches.is_empty() or pinch_mode:
		_kosongkan_sentuhan()

func _physics_process(_delta: float) -> void:
	_semak_lepas_fizikal()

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

	# Web di PC: zoom dikunci pada maksimum; abaikan semua input zoom.
	if _web_pc_kunci_zoom:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				get_viewport().set_input_as_handled()
				return
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			return

	# Web/Safari: lepas jari kadang-kadang sampai sebagai tetikus tiruan sahaja.
	# Buang jari hantu tunggal supaya cubitan seterusnya tidak tersekat.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _touch_device and event.device == InputEvent.DEVICE_ID_EMULATION:
			if touches.size() <= 1:
				_kosongkan_sentuhan()

	# DETECT SENTUHAN JARI
	if event is InputEventScreenTouch:
		_touch_device = true
		# Sentuhan yang dibatalkan sistem (touchcancel pelayar) mesti dibuang,
		# kalau tidak index itu kekal sebagai "jari" selama-lamanya.
		if event.pressed and not event.canceled:
			# State pinch_mode tanpa sebarang jari ialah sisa lama: buang dulu.
			if touches.is_empty() and pinch_mode:
				pinch_mode = false
				last_pinch_distance = 0.0
			# Web/Safari: jari hantu daripada gesture lama boleh tinggal dalam
			# `touches`. Bila Input fizikal menunjukkan tiada jari sedang
			# ditekan, sentuhan lama itu pasti hantu; buang sebelum jari baharu
			# supaya ia tidak disangka cubitan dua jari (pinch palsu).
			if not touches.is_empty() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				touches.clear()
				pinch_mode = false
				last_pinch_distance = 0.0
			_tanda_tekan_fizikal()
			touches[event.index] = event.position
			if touches.size() >= 2:
				_mula_cubit()
		else:
			touches.erase(event.index)
			if touches.size() < 2:
				last_pinch_distance = 0.0
			if touches.is_empty():
				pinch_mode = false
				_pantau_lepas_fizikal = false
				_tekan_fizikal_dilihat = false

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

## Kesan web di PC (bukan phone/tablet) melalui User-Agent pelayar.
func _web_ialah_pc() -> bool:
	if not OS.has_feature("web"):
		return false
	var ua := ""
	if Engine.has_singleton("JavaScriptBridge"):
		var hasil = JavaScriptBridge.eval("navigator.userAgent", true)
		ua = str(hasil)
	var ual := ua.to_lower()
	if ual.find("mobile") != -1 or ual.find("android") != -1 \
			or ual.find("iphone") != -1 or ual.find("ipad") != -1 \
			or ual.find("tablet") != -1:
		return false
	# Jika UA kosong/tak tersedia, anggap bukan web PC (elak kunci salah).
	if ua.strip_edges() == "":
		return false
	return true

func _handle_scroll_zoom(arah: float) -> void:
	# Web di PC: zoom dikunci pada had web PC.
	if _web_pc_kunci_zoom:
		zoom = Vector2(zoom_web_pc_maks, zoom_web_pc_maks)
		return
	var new_zoom: float = zoom.x * (1.0 + arah * zoom_scroll_step)
	new_zoom = clamp(new_zoom, min_zoom, max_zoom)
	zoom = Vector2(new_zoom, new_zoom)

func _mouse_di_atas_ui() -> bool:
	# Jangan zoom bila kursor berada di atas butang/panel HUD
	var kawalan: Control = get_viewport().gui_get_hovered_control()
	return kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE

func _handle_pinch() -> void:
	# Web di PC: zoom dikunci pada had web PC.
	if _web_pc_kunci_zoom:
		zoom = Vector2(zoom_web_pc_maks, zoom_web_pc_maks)
		return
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
