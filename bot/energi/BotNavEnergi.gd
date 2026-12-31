extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav stesen cas. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "energi", enjin)

func _sumber_modul() -> String:
	return "energi"
