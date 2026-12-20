extends "res://server/server.gd"

## Pembantu ujian sahaja: server biasa + tindakan pada setiap episod putus.
## --email-uji=a@b.test --tindakan-putus=buang,tiada,bunuh
## buang = server despawn char serta-merta (simulasi kick/despawn)
## bunuh = bunuh char ketika putus melalui logik vital server biasa
## tiada = biar grace berjalan biasa

var _email_uji := ""
var _tindakan: Array = []
var _episod := {}
var _bil_episod := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--email-uji="):
			_email_uji = arg.trim_prefix("--email-uji=")
		elif arg.begins_with("--tindakan-putus="):
			_tindakan = arg.trim_prefix("--tindakan-putus=").split(",", false)
	super._ready()

func _process(delta: float) -> void:
	super._process(delta)
	if _email_uji == "" or _tindakan.is_empty():
		return
	for id in _klien.keys().duplicate():
		if not _klien.has(int(id)):
			continue
		var k: Dictionary = _klien[int(id)]
		if str(k.get("email", "")) != _email_uji or not bool(k.get("putus", false)):
			continue
		var kunci := "%d:%d" % [int(id), int(k.get("putus_masa", 0))]
		if _episod.has(kunci):
			continue
		_episod[kunci] = true
		var tindakan := str(_tindakan[mini(_bil_episod, _tindakan.size() - 1)])
		_bil_episod += 1
		print("[BantuGrace] episod=%d id=%d tindakan=%s" % [_bil_episod, int(id), tindakan])
		if tindakan == "buang":
			_buang_klien(int(id), "uji despawn")
		elif tindakan == "bunuh":
			var v: Dictionary = _vital_email(_email_uji)
			var pos: Vector2 = k.get("pos", Vector2.ZERO)
			var hasil: Dictionary = _vital_terapkan_kerosakan(int(id), _email_uji, v, {"jumlah": 100.0})
			_hantar_kesan_kerosakan(int(id), hasil)
			print("[BantuGrace] bunuh pos=(%.1f,%.1f) hp=%d mati=%s" % [
				pos.x, pos.y, int(v.get("hp", -1)), str(v.get("mati", false))])
