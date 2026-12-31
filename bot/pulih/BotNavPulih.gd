extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav pulih. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "pulih", enjin)

func _sumber_modul() -> String:
	return "pulih"
