extends Node

## Ujian headless: pemain berjalan kaki dapat 5 ketukan / 5 drop daripada
## meteorit (HP 10, tolak 2 setiap ketukan). Kapal lombong kekal 1 HP setiap
## ketukan (10 ketukan / 10 drop) — diuji dalam test_hujung_gerudi_lombong.

const METEORIT := preload("res://scene/meteorite/meteoritecluster.tscn")

var _lulus := true

func _semak(syarat: bool, mesej: String) -> void:
	if not syarat:
		_lulus = false
		print("[GAGAL] ", mesej)
	else:
		print("[OK] ", mesej)

func _ready() -> void:
	var meteor: Node2D = METEORIT.instantiate()
	add_child(meteor)
	await get_tree().process_frame
	_semak(int(meteor.get("hp")) == 10 and int(meteor.get("hp_maks")) == 10, "meteorit mula dengan 10 HP")
	var jangkaan := [8, 6, 4, 2]
	var betul := true
	for i in jangkaan.size():
		meteor.call("take_damage")
		if int(meteor.get("hp")) != jangkaan[i]:
			betul = false
		_semak(int(meteor.get("jumlah_dilombong")) == i + 1, "ketukan pemain %d direkod" % (i + 1))
	_semak(betul, "4 ketukan pertama: HP 10 -> 8 -> 6 -> 4 -> 2 (tolak 2 setiap ketukan)")
	meteor.call("take_damage")
	_semak(int(meteor.get("hp")) == 0 and int(meteor.get("jumlah_dilombong")) == 5, "ketukan ke-5 habiskan HP (5 ketukan = 5 drop)")
	_semak(meteor.is_queued_for_deletion(), "meteorit pecah selepas 5 ketukan")
	print("LULUS=%s" % _lulus)
	get_tree().quit(0 if _lulus else 1)
