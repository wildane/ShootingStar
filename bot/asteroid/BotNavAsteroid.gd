extends "res://bot/nav/BotNavModul.gd"

## Adaptor nav asteroid. Enjin kongsi: bot/nav/BotNav.gd.

func _init(b: Node, enjin = null) -> void:
	super(b, "asteroid", enjin)

func _sumber_modul() -> String:
	return "asteroid"

func grid() -> Node:
	return _e().grid()

func ada_grid() -> bool:
	return _e().ada_grid()

func di_asteroid() -> bool:
	return _e().di_asteroid()

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	return await _e().jalan_grid_asteroid(sasaran, julat, maks_saat, label, berhenti_gate)

func jalan_grid_tanpa_had(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	return await _e().jalan_grid_asteroid(sasaran, julat, maks_saat, label, berhenti_gate, true)

func pergi_ke(sasaran: Vector2, opsyen: Dictionary = {}) -> bool:
	var o: Dictionary = opsyen.duplicate()
	if not o.has("mod"):
		o["mod"] = "asteroid"
	return await _e().pergi_ke(sasaran, o)

func boleh_capai(sasaran: Vector2) -> bool:
	return _e().boleh_capai_asteroid(sasaran)
