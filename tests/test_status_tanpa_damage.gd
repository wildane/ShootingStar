extends Node2D

## Ujian regresi: Hunger/Thirsty kosong menolak HP ikut kadar sedia ada (SP dan MP),
## bar hunger/thirsty masih turun, dan flag DAMAGE_BILA_KOSONG dihidupkan.
## SP: default
## MP: --mod=mp --url=ws://127.0.0.1:8899 (fixture /tmp/status_mp, layout@shootingstar.test)

const StatusPemainRef := preload("res://scene/astro/StatusPemain.gd")

var MODE := "sp"
var URL := "ws://127.0.0.1:8899"
var EMAIL := "layout@shootingstar.test"
var lulus: bool = true
var _init := false
var _vital_init: Dictionary = {}
var _vital_terakhir: Dictionary = {}
var _hp_berubah := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
		elif arg.begins_with("--url="):
			URL = arg.trim_prefix("--url=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _on_init(data) -> void:
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("vital", null)) == TYPE_DICTIONARY:
		_vital_init = data["vital"].duplicate(true)
		_vital_terakhir = data["vital"].duplicate(true)
	_init = true

func _on_vital(v) -> void:
	if typeof(v) != TYPE_DICTIONARY:
		return
	_vital_terakhir = v.duplicate(true)
	if int(v.get("hp", 5)) < 5:
		_hp_berubah = true

func _semak_langkah() -> void:
	_semak(StatusPemainRef.DAMAGE_BILA_KOSONG == true,
		"0: flag DAMAGE_BILA_KOSONG dihidupkan")
	var hasil: Dictionary = StatusPemainRef.langkah(50.0, 50.0, 0.0, 0.0, 31.0)
	_semak(float(hasil["hunger"]) < 50.0 and float(hasil["thirsty"]) < 50.0,
		"0b: bar hunger/thirsty masih turun (%.2f, %.2f)" % [float(hasil["hunger"]), float(hasil["thirsty"])])
	_semak(int(hasil["kerosakan"]) == 0,
		"0c: bar belum kosong, tiada kerosakan (%d)" % int(hasil["kerosakan"]))
	var paksa: Dictionary = StatusPemainRef.langkah(0.0, 0.0, 100.0, 100.0, 1.0)
	_semak(int(paksa["kerosakan"]) == 13 and int(paksa.get("tik_lapar", 0)) == 5
		and int(paksa.get("tik_dahaga", 0)) == 8,
		"0d: timer tick 20s/12s kira kerosakan 13 dan 5+8 tick")

func _uji_sp() -> void:
	await _semak_langkah()
	var pemain: Node = load("res://scene/astro/astro2.tscn").instantiate()
	add_child(pemain)
	await _tunggu(120)
	var status = pemain.get_node_or_null("StatusPemain")
	var hc = pemain.get_node_or_null("HealthComponent")
	_semak(status != null and hc != null, "SP1: StatusPemain dan HealthComponent wujud")
	if status == null or hc == null:
		return
	status.set("rangkaian", false)
	hc.set("hp", 5)
	hc.set("is_dead", false)
	# Bar masih turun bila nilai bukan sifar.
	status.set("hunger", 50.0)
	status.set("thirsty", 50.0)
	await _tunggu(1200)
	var h1: float = float(status.get("hunger"))
	var t1: float = float(status.get("thirsty"))
	_semak(h1 < 50.0 and t1 < 50.0,
		"SP2: bar hunger/thirsty masih turun (%.3f, %.3f)" % [h1, t1])
	_semak(int(hc.get("hp")) == 5, "SP3: HP kekal 5 semasa bar turun")
	# Hunger 0, Thirsty 0, tunggu lebih 30 saat: 2 tick dahaga + 1 tick lapar = -3 HP.
	status.set("hunger", 0.0)
	status.set("thirsty", 0.0)
	status.set("_baki_lapar", 0.0)
	status.set("_baki_dahaga", 0.0)
	await _tunggu(31200)
	_semak(float(status.get("hunger")) == 0.0 and float(status.get("thirsty")) == 0.0,
		"SP4: hunger dan thirsty kekal 0 selepas 31 saat")
	_semak(int(hc.get("hp")) == 2,
		"SP5: HP turun ke %d selepas 31 saat hunger=0 thirsty=0" % int(hc.get("hp")))
	_semak(not bool(hc.get("is_dead")) and float(status.get("hunger")) <= 0.001,
		"SP6: pemain masih hidup dan nilai status kekal")

func _uji_mp() -> void:
	await _semak_langkah()
	NetworkManager.vital_update.connect(_on_vital)
	NetworkManager.init_received.connect(_on_init)
	NetworkManager.connect_server(URL, EMAIL, "StatusTest")
	var akhir := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < akhir and not _init:
		await get_tree().process_frame
	_semak(_init and not _vital_init.is_empty(), "MP1: klien bersambung dan terima init vital")
	if not _init or _vital_init.is_empty():
		return
	_semak(int(_vital_init.get("hp", -1)) == 5 and float(_vital_init.get("hunger", -1.0)) == 0.0
		and float(_vital_init.get("thirsty", -1.0)) == 0.0,
		"MP2: vital awal server hp=5 hunger=0 thirsty=0 (hp=%s h=%s t=%s)" % [
			str(_vital_init.get("hp")), str(_vital_init.get("hunger")), str(_vital_init.get("thirsty"))])
	await _tunggu(31200)
	if not _vital_terakhir.is_empty():
		_semak(int(_vital_terakhir.get("hp", -1)) == 2 and _hp_berubah,
			"MP3: HP turun ke 2 selepas 31 saat hunger=0 thirsty=0 (terakhir %s)" % str(_vital_terakhir.get("hp")))
		_semak(float(_vital_terakhir.get("hunger", -1.0)) <= 0.001
			and float(_vital_terakhir.get("thirsty", -1.0)) <= 0.001,
			"MP4: hunger dan thirsty kekal 0 (%.3f, %.3f)" % [
				float(_vital_terakhir.get("hunger", -1.0)), float(_vital_terakhir.get("thirsty", -1.0))])
	else:
		_semak(false, "MP3: vital terakhir diterima")
	NetworkManager.putuskan()
	await _tunggu(150)

func _jalan() -> void:
	if MODE == "mp":
		await _uji_mp()
	else:
		await _uji_sp()
	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
