extends RefCounted

var bot: Node

func _init(b: Node) -> void:
	bot = b

func lepas_semua_wasd() -> void:
	if bot != null and bot.bot_input_lombong != null:
		bot.bot_input_lombong.lepas_semua_wasd()

func tekan_wasd(kunci: Array) -> void:
	if bot != null and bot.bot_input_lombong != null:
		bot.bot_input_lombong.tekan_wasd(kunci)

func klik_dunia(pos_dunia: Vector2) -> void:
	if bot != null and bot.bot_input_lombong != null:
		await bot.bot_input_lombong.klik_dunia(pos_dunia)