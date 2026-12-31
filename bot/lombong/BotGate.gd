extends RefCounted

## Pembalut nipis gate untuk keserasian. Semua pemilihan gate sah dan laluan
## masuk/keluar dibuat oleh resolver kongsi BotGateStorage.

var bot: Node

func _init(b: Node) -> void:
	bot = b

func cari_gate(destinasi: Vector2 = Vector2.INF) -> Node2D:
	if bot == null or not is_instance_valid(bot):
		return null
	var gs = bot.get("bot_gate_storage")
	if gs != null and is_instance_valid(gs) and gs.has_method("cari_gate"):
		return gs.call("cari_gate", destinasi)
	return null

func pergi_dan_guna_gate(ke_angkasa: bool, destinasi: Vector2 = Vector2.INF) -> bool:
	if bot == null or not is_instance_valid(bot):
		return false
	var gs = bot.get("bot_gate_storage")
	if gs == null or not is_instance_valid(gs) or not gs.has_method("pergi_dan_guna_gate"):
		return false
	var ok: bool = await gs.call("pergi_dan_guna_gate", ke_angkasa, destinasi)
	return ok
