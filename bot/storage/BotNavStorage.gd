extends RefCounted

var bot: Node

func _init(b: Node) -> void:
	bot = b

func _nav() -> Variant:
	if bot != null and bot.bot_nav_lombong != null:
		return bot.bot_nav_lombong
	return null

func jalan_ke(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 12.0, label: String = "") -> bool:
	var nav = _nav()
	if nav == null:
		return false
	return await nav.jalan_ke(sasaran, julat, maks_saat, label)

func jalan_grid(sasaran: Vector2, julat: float = 4.0, maks_saat: float = 20.0, label: String = "", berhenti_gate: bool = false) -> bool:
	var nav = _nav()
	if nav == null:
		return false
	return await nav.jalan_grid(sasaran, julat, maks_saat, label, berhenti_gate)

func di_base() -> bool:
	var nav = _nav()
	if nav == null:
		return bot._di_base() if bot != null else false
	return bool(nav.di_base())

func boleh_capai(sasaran: Vector2) -> bool:
	var nav = _nav()
	if nav == null:
		return true
	return bool(nav.boleh_capai(sasaran))