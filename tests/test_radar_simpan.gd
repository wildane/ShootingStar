extends Node

## Ujian kecil simpan/muat radar Part B (SP) dan data rosak.
## Jalankan dengan XDG_DATA_HOME=/tmp/... supaya fail pemain sebenar tidak disentuh.

const SKRIP_RADAR := preload("res://scene/ui/MapOverlay.gd")
const FAIL := "user://pemain_radar.json"

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tulis(teks: String) -> void:
	var f := FileAccess.open(FAIL, FileAccess.WRITE)
	if f != null:
		f.store_string(teks)
		f.close()


func _hapus() -> void:
	if FileAccess.file_exists(FAIL):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL))


func _peta_baru() -> CanvasLayer:
	var p := SKRIP_RADAR.new()
	add_child(p)
	return p


func _jalan() -> void:
	NetworkManager.aktif = false
	_hapus()

	# 1. Data rosak / lama: mula kosong, tiada crash.
	var rosak := [
		"{rosak", "null", "123", "[]", "{}", "{\"lokal\": \"rosak\"}",
		"{\"lokal\": [1, \"x\"]}", "{\"lokal\": [1, 2, 3]}",
		"{\"lokal\": [999999999, 2]}", "{\"lokal\": [\"1\", 2]}",
	]
	for i in range(rosak.size()):
		_tulis(rosak[i])
		var p := _peta_baru()
		_semak(p.bilangan_sel_diterokai() == 0, "data rosak #%d -> kosong" % i)
		p.free()

	# 2. muat_data_radar menolak bentuk tidak sah tanpa crash.
	var p2 := _peta_baru()
	for mentah in [null, "abc", [1, 2, 3], [1, "x"], [INF, 2], [1, 2, "z", 4]]:
		p2.muat_data_radar(mentah)
		_semak(p2.bilangan_sel_diterokai() == 0, "muat tolak data tidak sah")
	p2.queue_free()

	# 3. Simpan -> muat semula (SP, ikut slot pemain).
	_hapus()
	var p3 := _peta_baru()
	p3._dilalui[Vector2i(10, 20)] = true
	p3._dilalui[Vector2i(-3, 4)] = true
	p3._kotor = true
	p3.simpan_sekarang()
	_semak(FileAccess.file_exists(FAIL), "fail JSON radar lokal ditulis")
	var data = JSON.parse_string(FileAccess.get_file_as_string(FAIL))
	_semak(typeof(data) == TYPE_DICTIONARY, "fail JSON ialah dictionary")
	var kunci: String = p3._kunci_lokal()
	_semak(data.has(kunci), "kunci pemain '%s' wujud" % kunci)
	_semak(typeof(data.get(kunci)) == TYPE_ARRAY and data[kunci].size() == 4,
		"senarai sel flat [x,y,...] disimpan")
	p3.free()

	var p4 := _peta_baru()
	_semak(p4.bilangan_sel_diterokai() == 2, "rekod dimuat semula (2 sel)")
	_semak(p4.sel_diterokai(Vector2(10.5 * 20.0, 20.5 * 20.0)),
		"sel (10,20) terang selepas muat")
	_semak(p4.sel_diterokai(Vector2(-2.5 * 20.0, 4.5 * 20.0)),
		"sel (-3,4) terang selepas muat")
	p4.free()

	# 4. Simpan automatik masa keluar dunia (_exit_tree).
	_hapus()
	var p5 := _peta_baru()
	p5._dilalui[Vector2i(7, 8)] = true
	p5._kotor = true
	p5.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(FileAccess.file_exists(FAIL), "simpan automatik masa keluar dunia")
	var p6 := _peta_baru()
	_semak(p6.bilangan_sel_diterokai() == 1, "rekod keluar dunia dimuat semula")
	p6.free()

	print("LULUS=%s" % lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
