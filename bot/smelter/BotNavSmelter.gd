extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav smelter. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "smelter", enjin)

func _sumber_modul() -> String:
	return "smelter"
