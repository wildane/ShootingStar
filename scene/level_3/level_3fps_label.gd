extends Label

@export_range(6, 72, 1) var font_size: int = 16:
	set(value):
		font_size = value
		add_theme_font_size_override("font_size", font_size)

var _masa_kemas_kini: float = 0.0
const SELA_KEMAS_KINI: float = 0.25

func _ready():
	add_theme_font_size_override("font_size", font_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kemas_kini()

func _process(delta):
	_masa_kemas_kini += delta
	if _masa_kemas_kini < SELA_KEMAS_KINI:
		return
	_masa_kemas_kini = 0.0
	_kemas_kini()

func _kemas_kini() -> void:
	var fps := int(Performance.get_monitor(Performance.TIME_FPS))
	var cpu_ms := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var mem_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
	var baris1 := "FPS %d | CPU %.1fms | Mem %.0fMB" % [fps, cpu_ms, mem_mb]
	# Singleplayer: cukup satu baris FPS/CPU/Memory (tiada sambungan rangkaian).
	if not NetworkManager.aktif:
		text = baris1
		return
	var ping_teks := "%dms" % NetworkManager.ping_ms if NetworkManager.ping_ms >= 0 else "--"
	var protokol := NetworkManager.label_protokol_semasa()
	var status := "OK" if NetworkManager.is_ready and NetworkManager.socket != null else "OFF"
	var baris2 := "Ping %s | Net %.1fKB/s | %s %s" % [
		ping_teks, NetworkManager.kelajuan_data_kbs, protokol, status
	]
	text = baris1 + "\n" + baris2
