extends Node

## Ujian butang Exit desktop: hanya desktop, UI ada, dan helper quit bersih.

const SKRIP_KELUAR := preload("res://scene/ui/ButangKeluar.gd")
const MENU := preload("res://scene/main_menu/main_menu.tscn")
const SAVE_MENU := preload("res://scene/ui/SaveMenu.gd")

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	_semak(SKRIP_KELUAR.ialah_desktop("Linux"), "desktop: Linux YA")
	_semak(SKRIP_KELUAR.ialah_desktop("Windows"), "desktop: Windows YA")
	_semak(SKRIP_KELUAR.ialah_desktop("macOS"), "desktop: macOS YA")
	_semak(not SKRIP_KELUAR.ialah_desktop("Web"), "desktop: Web TIDAK")
	_semak(not SKRIP_KELUAR.ialah_desktop("iOS"), "desktop: iOS TIDAK")
	_semak(not SKRIP_KELUAR.ialah_desktop("Android"), "desktop: Android TIDAK")
	_semak(SKRIP_KELUAR.ialah_desktop(), "desktop: OS semasa headless Linux YA")

	# Menu utama: butang Exit ada dan boleh ditekan (tidak memanggil quit di sini).
	var menu := MENU.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var exit_menu: Node = menu.find_child("ButangExit", true, false)
	_semak(exit_menu != null and (exit_menu as Button).text == "Exit", "menu utama: butang Exit wujud")
	_semak(exit_menu != null and (exit_menu as Button).is_visible_in_tree(), "menu utama: butang Exit kelihatan")

	# Menu dalam game (SaveMenu): butang Exit dalam hub.
	var sm: CanvasLayer = SAVE_MENU.new()
	add_child(sm)
	await get_tree().process_frame
	sm.call("_tunjuk_hub")
	var exit_sm: Node = sm.find_child("ButangExit", true, false)
	_semak(exit_sm != null and (exit_sm as Button).text == "Exit", "menu dalam game: butang Exit wujud")
	_semak(exit_sm != null and (exit_sm as Button).is_visible_in_tree(), "menu dalam game: butang Exit kelihatan")

	# Helper bersih: tidak crash dan tidak menutup proses bila benar_benar=false.
	SKRIP_KELUAR.keluar_bersih(get_tree(), false)
	_semak(true, "keluar_bersih(false): selesai tanpa crash")
	print("LULUS=" + str(lulus))
	get_tree().quit(0 if lulus else 1)
