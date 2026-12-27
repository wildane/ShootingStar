extends RefCounted

## Safe area peranti (status bar/notch kamera iPhone).
## Semua nilai inset dalam unit kanvas logik (sama dengan offset Control HUD).
## Desktop/web/Android tanpa notch memberi inset 0.0.

## Paksa nilai inset untuk ujian. -1.0 = guna DisplayServer sebenar.
static var inset_paksa: float = -1.0
static var inset_bawah_paksa: float = -1.0

## Inset atas peranti semasa dalam unit kanvas logik.
static func inset_atas() -> float:
	if inset_paksa >= 0.0:
		return inset_paksa
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null or pokok.root == null:
		return 0.0
	var tetingkap := DisplayServer.window_get_size()
	if tetingkap.x <= 0 or tetingkap.y <= 0:
		return 0.0
	return inset_atas_dari(DisplayServer.get_display_safe_area(),
		Vector2(tetingkap), pokok.root.get_visible_rect().size)

## Inset bawah peranti semasa (home indicator) dalam unit kanvas logik.
static func inset_bawah() -> float:
	if inset_bawah_paksa >= 0.0:
		return inset_bawah_paksa
	var pokok := Engine.get_main_loop() as SceneTree
	if pokok == null or pokok.root == null:
		return 0.0
	var tetingkap := DisplayServer.window_get_size()
	if tetingkap.x <= 0 or tetingkap.y <= 0:
		return 0.0
	return inset_bawah_dari(DisplayServer.get_display_safe_area(),
		Vector2(tetingkap), pokok.root.get_visible_rect().size)

## Kira inset atas (unit logik) daripada rect safe area (piksel skrin).
## safe.position.y = ketinggian status bar/notch dalam piksel.
static func inset_atas_dari(safe: Rect2, saiz_tetingkap: Vector2, saiz_logik: Vector2) -> float:
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return 0.0
	if saiz_tetingkap.x <= 0.0 or saiz_tetingkap.y <= 0.0 or saiz_logik.y <= 0.0:
		return 0.0
	var inset_piksel: float = maxf(0.0, safe.position.y)
	if inset_piksel <= 0.0:
		return 0.0
	return inset_piksel * (saiz_logik.y / saiz_tetingkap.y)

## Kira inset bawah (unit logik) daripada rect safe area (piksel skrin).
static func inset_bawah_dari(safe: Rect2, saiz_tetingkap: Vector2, saiz_logik: Vector2) -> float:
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return 0.0
	if saiz_tetingkap.x <= 0.0 or saiz_tetingkap.y <= 0.0 or saiz_logik.y <= 0.0:
		return 0.0
	var inset_piksel: float = maxf(0.0, saiz_tetingkap.y - safe.end.y)
	if inset_piksel <= 0.0:
		return 0.0
	return inset_piksel * (saiz_logik.y / saiz_tetingkap.y)

## Tetapkan offset atas/bawah Control kepada nilai asas + inset atas.
## Control tidak berubah apabila inset 0.
static func alih_atas(control: Control, asas_atas: float, asas_bawah: float, inset: float = NAN) -> void:
	if control == null or not is_instance_valid(control):
		return
	var tambah: float = inset if not is_nan(inset) else inset_atas()
	control.offset_top = asas_atas + tambah
	control.offset_bottom = asas_bawah + tambah
