extends Node

## Pemerhati ujian (duduk di /root, kekal selepas tukar scene):
## pastikan butang Back to Menu selepas CONNECTION LOST benar-benar membawa
## pemain ke main_menu.tscn, kemudian cetak keputusan dan keluar.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_perhati")

func _perhati() -> void:
	var akhir := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs != null and cs.scene_file_path == "res://scene/main_menu/main_menu.tscn":
			var lulus_awal := bool(get_meta("lulus_awal", false))
			print(("LULUS  " if lulus_awal else "GAGAL  ") + "P5: butang Back to Menu kembali ke main_menu selepas alert")
			print("LULUS=%s" % lulus_awal)
			get_tree().quit(0 if lulus_awal else 1)
			return
	print("GAGAL  P5: butang Back to Menu tidak kembali ke main_menu")
	print("LULUS=false")
	get_tree().quit(1)
