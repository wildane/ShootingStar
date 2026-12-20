extends CanvasLayer

## Dialog "CONNECTION LOST" bila sambungan multiplayer terputus (contohnya
## selepas app di-minimize di telefon). Gaya ikut TemaPerabot/DialogSahkan:
## latar gelap lutsinar, kad navy berbirik cyan, satu butang kembali ke menu.
##
## Dibina oleh MultiplayerWorld._on_terputus().

const TemaPerabot := preload("res://scene/ui/TemaPerabot.gd")
## Lapisan dialog: lebih tinggi daripada semua panel UI.
const LAPIS_DIALOG: int = LapisanPanelUI.LAPIS_DIALOG

func _ready() -> void:
	name = "NotisTerputus"
	layer = LAPIS_DIALOG
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bina()

func _bina() -> void:
	var dim := ColorRect.new()
	dim.name = "LatarGelap"
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var pusat := CenterContainer.new()
	pusat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pusat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pusat)

	var kad := PanelContainer.new()
	kad.name = "KadTerputus"
	kad.custom_minimum_size = Vector2(210.0, 0.0)
	kad.mouse_filter = Control.MOUSE_FILTER_STOP
	TemaPerabot.pasang(kad)
	pusat.add_child(kad)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 6)
	kad.add_child(susun)

	var tajuk := Label.new()
	tajuk.name = "Tajuk"
	tajuk.text = "CONNECTION LOST"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 11)
	susun.add_child(tajuk)

	var mesej := Label.new()
	mesej.name = "Mesej"
	mesej.text = "Your connection to the server was lost.\nGo back to the menu to connect again."
	mesej.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mesej.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mesej.add_theme_font_size_override("font_size", 9)
	mesej.add_theme_color_override("font_color", Color(0.62, 0.78, 0.88, 1.0))
	susun.add_child(mesej)

	var butang := Button.new()
	butang.name = "ButangMenu"
	butang.text = "Back to Menu"
	butang.focus_mode = Control.FOCUS_NONE
	butang.pressed.connect(_ke_menu)
	susun.add_child(butang)

	Sfx.pasang_klik(kad)

func _ke_menu() -> void:
	NetworkManager.putuskan()
	get_tree().paused = false
	await SceneTransition.pudar_ke_hitam(0.2)
	get_tree().change_scene_to_file("res://scene/main_menu/main_menu.tscn")
