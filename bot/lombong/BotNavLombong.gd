extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav lombong. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "lombong", enjin)

func _sumber_modul() -> String:
	return "lombong"
