extends Node2D

## Ujian regresi iPhone: drag preview perabot dalam mod letak.
## - Sentuhan yang bermula semasa cooldown 0.2s tetap direkod; drag pertama
##   tidak guna posisi lama (penyebab preview lompat jauh).
## - Drag tanpa sentuhan press (jari tak dikenali) tidak menggerakkan preview.
## - Jari kedua (indeks lain) tidak menggerakkan preview.

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const PREVIEW := preload("res://scene/level_3/build_system/PowerInverter/PowerInverterPreview.tscn")

var lulus: bool = true

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	call_deferred("_jalan")

func _jalan() -> void:
	var bm: Node = get_node("/root/BuildManager")
	bm.call("tamatkan_pembinaan")
	var p: Node2D = PREVIEW.instantiate()
	add_child(p)
	await _tunggu()
	JADUAL.letak_preview(p, Vector2(120.0, 120.0))
	bm.set("hologram_aktif", p)
	bm.set("mod_pembinaan", true)
	bm.set("guna_mouse", false)
	bm.set("boleh_terima_sentuhan", false)
	bm.set("jari_bina", -1)
	bm.set("jari_aktif", -1)
	bm.set("_tekan_atas_ui_preview", false)
	# Posisi jari lama (contoh tap butang menu Build sebelum ini).
	bm.set("posisi_jari_terakhir", Vector2(0.0, 0.0))

	var pos_awal: Vector2 = p.global_position
	# 1) Drag tanpa press direkod: tidak boleh lompat.
	var drag_liar := InputEventScreenDrag.new()
	drag_liar.index = 0
	drag_liar.position = Vector2(500.0, 500.0)
	drag_liar.relative = Vector2(500.0, 500.0)
	bm.call("_input", drag_liar)
	_semak(p.global_position == pos_awal,
		"D1: drag tanpa sentuhan press tidak menggerakkan preview")

	# 2) Press berlaku semasa cooldown (boleh_terima_sentuhan=false),
	# kemudian drag 20px: preview ikut jari, bukan lompat 200px.
	var tekan := InputEventScreenTouch.new()
	tekan.index = 0
	tekan.pressed = true
	tekan.position = Vector2(200.0, 200.0)
	bm.call("_input", tekan)
	bm.set("boleh_terima_sentuhan", true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(220.0, 200.0)
	drag.relative = Vector2(20.0, 0.0)
	bm.call("_input", drag)
	var gerak: float = p.global_position.distance_to(pos_awal)
	_semak(gerak > 0.0 and gerak <= 40.0,
		"D2: drag selepas press semasa cooldown bergerak ikut jari (%.1f px, bukan lompat jauh)" % gerak)

	# 3) Jari kedua tidak menggerakkan preview.
	var pos_sebelum_jari2: Vector2 = p.global_position
	var drag2 := InputEventScreenDrag.new()
	drag2.index = 1
	drag2.position = Vector2(300.0, 200.0)
	drag2.relative = Vector2(80.0, 0.0)
	bm.call("_input", drag2)
	_semak(p.global_position == pos_sebelum_jari2,
		"D3: jari kedua tidak menggerakkan preview")

	# 4) Drag berterusan ikut jari dan preview kekal sah.
	var pos_sebelum: Vector2 = p.global_position
	var drag3 := InputEventScreenDrag.new()
	drag3.index = 0
	drag3.position = Vector2(240.0, 200.0)
	drag3.relative = Vector2(20.0, 0.0)
	bm.call("_input", drag3)
	var gerak2: float = p.global_position.distance_to(pos_sebelum)
	_semak(gerak2 > 0.0 and gerak2 <= 40.0 and is_instance_valid(p) and bm.get("hologram_aktif") == p,
		"D4: drag berterusan bergerak ikut jari dan preview kekal")

	# 5) Lepas jari, drag seterusnya diabaikan sehingga sentuhan baharu.
	var lepas := InputEventScreenTouch.new()
	lepas.index = 0
	lepas.pressed = false
	lepas.position = Vector2(240.0, 200.0)
	bm.call("_input", lepas)
	var pos_lepas: Vector2 = p.global_position
	var drag4 := InputEventScreenDrag.new()
	drag4.index = 0
	drag4.position = Vector2(340.0, 200.0)
	drag4.relative = Vector2(100.0, 0.0)
	bm.call("_input", drag4)
	_semak(p.global_position == pos_lepas,
		"D5: lepas jari menghentikan drag sehingga sentuhan seterusnya")

	# 6) Drag kecil berulang (2 px setiap event, seperti skrin iPhone) mesti
	# terkumpul dan bergerak ikut jari. Sebelum ini setiap event di-snap semula
	# dari posisi preview lama, jadi gerakan kecil hilang dan preview tersangkut.
	JADUAL.letak_preview(p, Vector2(120.0, 120.0))
	var pos_kecil_awal: Vector2 = p.global_position
	var tekan_kecil := InputEventScreenTouch.new()
	tekan_kecil.index = 0
	tekan_kecil.pressed = true
	tekan_kecil.position = Vector2(200.0, 200.0)
	bm.call("_input", tekan_kecil)
	for i in 60:
		var drag_kecil := InputEventScreenDrag.new()
		drag_kecil.index = 0
		drag_kecil.position = Vector2(200.0 + float(i + 1) * 2.0, 200.0)
		drag_kecil.relative = Vector2(2.0, 0.0)
		bm.call("_input", drag_kecil)
	var gerak_kecil: float = p.global_position.x - pos_kecil_awal.x
	_semak(gerak_kecil >= 112.0 and is_instance_valid(p) and bool(bm.get("mod_pembinaan")),
		"D6: drag kecil berulang terkumpul ikut jari (%.1f px)" % gerak_kecil)

	bm.set("hologram_aktif", null)
	bm.set("mod_pembinaan", false)
	bm.set("boleh_terima_sentuhan", false)
	bm.set("jari_aktif", -1)
	p.queue_free()
	print("UJIAN SENTUH DRAG PREVIEW: " + ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
