extends "res://server/server.gd"

## Pembantu ujian sahaja: server biasa + cetus kematian hunger/thirst sebenar
## untuk email yang ditetapkan (tetapkan baki timer hampir tamat, kemudian
## biar _tick_vital server biasa yang menjalankan logik kematian).
## --email-hunger=a@b.test --email-thirst=c@d.test

var _email_hunger := ""
var _email_thirst := ""
var _dah_hunger := {}
var _dah_thirst := {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--email-hunger="):
			_email_hunger = arg.trim_prefix("--email-hunger=")
		elif arg.begins_with("--email-thirst="):
			_email_thirst = arg.trim_prefix("--email-thirst=")
	super._ready()

func _process(delta: float) -> void:
	super._process(delta)
	for id in _klien.keys().duplicate():
		if not _klien.has(int(id)) or not bool(_klien[int(id)].get("siap", false)):
			continue
		var email := str(_klien[int(id)].get("email", ""))
		if email == "":
			continue
		if email == _email_hunger and not _dah_hunger.has(id):
			_dah_hunger[id] = true
			var v: Dictionary = _vital_email(email)
			v["hp"] = 1
			v["hunger"] = 0.0
			v["thirsty"] = 100.0
			v["baki_lapar"] = StatusPemainRef.SELANG_KEROSAKAN_LAPAR - 0.01
			v["baki_dahaga"] = 0.0
			_vital_kirim_bila_berubah(int(id), v)
		elif email == _email_thirst and not _dah_thirst.has(id):
			_dah_thirst[id] = true
			var vt: Dictionary = _vital_email(email)
			vt["hp"] = 1
			vt["hunger"] = 100.0
			vt["thirsty"] = 0.0
			vt["baki_dahaga"] = StatusPemainRef.SELANG_KEROSAKAN_DAHAGA - 0.01
			_vital_kirim_bila_berubah(int(id), vt)
