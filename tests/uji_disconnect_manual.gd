extends Node

## Ujian MP headless: klien putus -> popup CONNECTION LOST serta-merta, tiada
## auto-reconnect; kembali ke menu -> medan kosong; sambung manual berjaya.
## Pemerhati duduk di /root supaya kekal selepas pertukaran scene.

func _ready() -> void:
	var pemerhati: Node = load("res://tests/uji_disconnect_manual_pemantau.gd").new()
	pemerhati.name = "PemantauPutusManual"
	get_tree().root.add_child.call_deferred(pemerhati)
