class_name DebugPanel
extends VBoxContainer

## Halaman Debug dalam menu dalam game. Bot Path lalai ON untuk paparan IPA.
## Mod debug bot lalai OFF dan hanya menyentuh bot NPC di server.

signal kembali

const TemaPerabotRef := preload("res://scene/ui/TemaPerabot.gd")

var butang_path: Button
var butang_debug_bot: Button
var label_status: Label
var input_x: LineEdit
var input_y: LineEdit
var pilihan_state: OptionButton
var label_teleport: Label
var pilihan_modul: OptionButton
const MODUL_DEBUG: Array = [["auto", "Auto"], ["mine", "Mine"], ["energi", "Energi"], ["craft", "Craft"], ["storage", "Storage"], ["pulih", "Pulih"], ["hunger", "Hunger"], ["thirsty", "Thirsty"], ["overweight", "Overweight"]]

func _ready() -> void:
	theme = TemaPerabotRef.bina_tema()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_CENTER

	var tajuk := Label.new()
	tajuk.name = "TajukDebug"
	tajuk.text = "DEBUG"
	tajuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk.add_theme_font_size_override("font_size", 13)
	add_child(tajuk)

	butang_path = _baris_togol("Bot Path", "ButangBotPath", _tekan_bot_path)
	butang_debug_bot = _baris_togol("Bot Debug", "ButangBotDebug", _tekan_bot_debug)

	var baris_modul := HBoxContainer.new()
	baris_modul.name = "BarisModulBot"
	baris_modul.add_theme_constant_override("separation", 4)
	add_child(baris_modul)
	var label_modul := Label.new()
	label_modul.name = "LabelModulBot"
	label_modul.text = "Modul Bot"
	label_modul.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_modul.add_theme_font_size_override("font_size", 9)
	baris_modul.add_child(label_modul)
	pilihan_modul = OptionButton.new()
	pilihan_modul.name = "PilihanModul"
	pilihan_modul.custom_minimum_size = Vector2(110, 23)
	pilihan_modul.add_theme_font_size_override("font_size", 9)
	for i in range(MODUL_DEBUG.size()):
		pilihan_modul.add_item(str(MODUL_DEBUG[i][1]), i)
	pilihan_modul.item_selected.connect(_pilih_modul)
	baris_modul.add_child(pilihan_modul)

	var tajuk_tp := Label.new()
	tajuk_tp.name = "TajukTeleport"
	tajuk_tp.text = "TELEPORT BOT"
	tajuk_tp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tajuk_tp.add_theme_font_size_override("font_size", 10)
	add_child(tajuk_tp)

	var baris_xy := HBoxContainer.new()
	baris_xy.name = "BarisKoordinat"
	baris_xy.add_theme_constant_override("separation", 4)
	add_child(baris_xy)

	input_x = LineEdit.new()
	input_x.name = "InputX"
	input_x.placeholder_text = "X"
	input_x.custom_minimum_size = Vector2(0, 24)
	input_x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_x.add_theme_font_size_override("font_size", 9)
	baris_xy.add_child(input_x)

	input_y = LineEdit.new()
	input_y.name = "InputY"
	input_y.placeholder_text = "Y"
	input_y.custom_minimum_size = Vector2(0, 24)
	input_y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_y.add_theme_font_size_override("font_size", 9)
	baris_xy.add_child(input_y)

	pilihan_state = OptionButton.new()
	pilihan_state.name = "PilihanState"
	pilihan_state.custom_minimum_size = Vector2(0, 24)
	pilihan_state.add_theme_font_size_override("font_size", 9)
	pilihan_state.add_item("Auto", 0)
	pilihan_state.add_item("Base", 1)
	pilihan_state.add_item("Angkasa", 2)
	add_child(pilihan_state)

	var baris_butang := HBoxContainer.new()
	baris_butang.name = "BarisTeleport"
	baris_butang.add_theme_constant_override("separation", 4)
	add_child(baris_butang)

	var butang_tp := Button.new()
	butang_tp.name = "ButangTeleport"
	butang_tp.text = "Teleport"
	butang_tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_tp.custom_minimum_size = Vector2(0, 26)
	butang_tp.add_theme_font_size_override("font_size", 9)
	butang_tp.pressed.connect(_tekan_teleport)
	baris_butang.add_child(butang_tp)

	var butang_saya := Button.new()
	butang_saya.name = "ButangTeleportSaya"
	butang_saya.text = "To Me"
	butang_saya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	butang_saya.custom_minimum_size = Vector2(0, 26)
	butang_saya.add_theme_font_size_override("font_size", 9)
	butang_saya.pressed.connect(_tekan_teleport_ke_saya)
	baris_butang.add_child(butang_saya)

	label_teleport = Label.new()
	label_teleport.name = "LabelTeleport"
	label_teleport.text = ""
	label_teleport.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_teleport.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_teleport.add_theme_font_size_override("font_size", 8)
	add_child(label_teleport)

	label_status = Label.new()
	label_status.name = "LabelStatus"
	label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_status.add_theme_font_size_override("font_size", 8)
	label_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label_status)

	var butang_kembali := Button.new()
	butang_kembali.name = "ButangKembali"
	butang_kembali.text = "Back"
	butang_kembali.custom_minimum_size = Vector2(0, 27)
	butang_kembali.add_theme_font_size_override("font_size", 10)
	butang_kembali.pressed.connect(func() -> void: kembali.emit())
	add_child(butang_kembali)

	sync_dari_network()

func _baris_togol(judul: String, nama: String, sasaran: Callable) -> Button:
	var baris := HBoxContainer.new()
	baris.name = "Baris" + nama
	baris.add_theme_constant_override("separation", 4)
	add_child(baris)
	var label := Label.new()
	label.name = "Label" + nama
	label.text = judul
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 9)
	baris.add_child(label)
	var butang := Button.new()
	butang.name = nama
	butang.text = "On"
	butang.custom_minimum_size = Vector2(48, 23)
	butang.add_theme_font_size_override("font_size", 9)
	butang.pressed.connect(sasaran)
	baris.add_child(butang)
	return butang

func sync_dari_network() -> void:
	if butang_path != null:
		butang_path.text = "On" if NetworkManager.bot_path_aktif else "Off"
	if butang_debug_bot != null:
		butang_debug_bot.text = "On" if NetworkManager.bot_debug_aktif else "Off"
	if pilihan_modul != null:
		var modul_aktif := NetworkManager.bot_modul_aktif if NetworkManager.bot_debug_aktif else "auto"
		for i in range(MODUL_DEBUG.size()):
			if str(MODUL_DEBUG[i][0]) == modul_aktif:
				pilihan_modul.select(i)
				break
	if label_status != null:
		var sambung := "Connected" if (NetworkManager.is_ready and NetworkManager.socket != null) else "Offline"
		label_status.text = "Bot Path: %s  |  Bot Debug: %s\nServer: %s" % [
			"ON" if NetworkManager.bot_path_aktif else "OFF",
			"ON" if NetworkManager.bot_debug_aktif else "OFF",
			sambung,
		]

func _tekan_bot_path() -> void:
	NetworkManager.set_bot_path(not NetworkManager.bot_path_aktif)
	sync_dari_network()

func _tekan_bot_debug() -> void:
	NetworkManager.set_bot_debug(not NetworkManager.bot_debug_aktif)
	sync_dari_network()

func _pilih_modul(index: int) -> void:
	var modul := "auto"
	if index >= 0 and index < MODUL_DEBUG.size():
		modul = str(MODUL_DEBUG[index][0])
	NetworkManager.set_bot_modul(modul)
	sync_dari_network()

func _modul_terpilih() -> String:
	if pilihan_modul == null:
		return "auto"
	var idx := pilihan_modul.selected
	if idx >= 0 and idx < MODUL_DEBUG.size():
		return str(MODUL_DEBUG[idx][0])
	return "auto"

func _state_terpilih() -> String:
	if pilihan_state == null:
		return "auto"
	match pilihan_state.selected:
		1:
			return "base"
		2:
			return "angkasa"
	return "auto"

func _tekan_teleport() -> void:
	var tx := str(input_x.text).strip_edges().replace(",", ".")
	var ty := str(input_y.text).strip_edges().replace(",", ".")
	if not tx.is_valid_float() or not ty.is_valid_float():
		label_teleport.text = "Masukkan X/Y yang sah."
		return
	var pos := Vector2(tx.to_float(), ty.to_float())
	if not NetworkManager.is_ready:
		label_teleport.text = "Teleport perlu sambungan server."
		return
	NetworkManager.hantar_teleport_bot(pos, _state_terpilih())
	label_teleport.text = "Teleport -> (%.0f, %.0f) %s" % [pos.x, pos.y, _state_terpilih()]

func _tekan_teleport_ke_saya() -> void:
	if not NetworkManager.is_ready:
		label_teleport.text = "Teleport perlu sambungan server."
		return
	var pos := Vector2.ZERO
	var cari := false
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and is_instance_valid(p) and bool(p.get_meta("local", false)):
			pos = (p as Node2D).global_position
			cari = true
			break
	if not cari:
		label_teleport.text = "Pemain tempatan tidak dijumpai."
		return
	NetworkManager.hantar_teleport_bot(pos, _state_terpilih())
	label_teleport.text = "Teleport ke pemain (%.0f, %.0f)" % [pos.x, pos.y]
