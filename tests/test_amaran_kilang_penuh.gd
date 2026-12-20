extends Node2D

## Ujian SP: amaran "Only one ship can be inside the Space Factory." mesti
## sementara, tidak berulang semasa cubaan sama, dan padam bila pemain jauh,
## tukar kenderaan, buka panel Player Inventory, atau tukar scene/kilang.

const KILANG := preload("res://scene/level_3/build_system/SpaceFactory/SpaceFactoryActual.tscn")
const INVENTORI_UI := preload("res://scene/Inventory/PlayerInventory.tscn")
const MESEJ := "Only one ship can be inside the Space Factory."

var lulus: bool = true
var kilang: Node2D
var kapal_dalam: CharacterBody2D
var kapal_luar: CharacterBody2D
var pemain: Node2D

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ada_amaran() -> bool:
	var kotak = kilang.get("_kotak_pesan") if is_instance_valid(kilang) else null
	var label = kilang.get("_pesan") if is_instance_valid(kilang) else null
	return kotak != null and label != null and kotak.visible and str(label.text) == MESEJ

func _letak_kapal(kapal: Node2D, pos: Vector2) -> void:
	kapal.global_position = kilang.global_position + pos

func _cubaan_baru() -> void:
	# Kapal keluar dari zon pintu supaya cubaan seterusnya dikira baru.
	_letak_kapal(kapal_luar, Vector2(260.0, 0.0))
	await _tunggu(120)
	_letak_kapal(kapal_luar, Vector2(0.0, 70.0))
	await _tunggu(150)

func _jalan() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.user_id = ""
	NetworkManager.email = ""

	pemain = Node2D.new()
	pemain.name = "PemainUji"
	add_child(pemain)
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	pemain.add_to_group("DalamKapal")

	kilang = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(500.0, 0.0)
	await _tunggu(80)

	kapal_dalam = CharacterBody2D.new()
	kapal_dalam.name = "KapalDalam"
	add_child(kapal_dalam)
	kapal_dalam.add_to_group("Spaceship")
	kapal_dalam.global_position = kilang.global_position

	kapal_luar = CharacterBody2D.new()
	kapal_luar.name = "KapalLuar"
	add_child(kapal_luar)
	kapal_luar.add_to_group("Spaceship")
	_letak_kapal(kapal_luar, Vector2(0.0, 70.0))
	pemain.global_position = kilang.global_position + Vector2(0.0, 76.0)
	await _tunggu(150)

	# 1) Amaran keluar sekali sahaja dan hilang sendiri walaupun kapal kekal
	# dekat pintu.
	_semak(_ada_amaran(), "sp1: amaran keluar bila kapal kedua dekat pintu kilang penuh")
	await _tunggu(3000)
	_semak(not _ada_amaran(), "sp2: amaran hilang sendiri (~2.5s) walaupun kapal masih dekat pintu")

	# 2) Cuba semula: amaran keluar sekali untuk cubaan baharu. Bergerak kecil
	# dalam zon pintu tidak meletakkan semula timer atau melonggok mesej.
	await _cubaan_baru()
	_semak(_ada_amaran(), "sp3: cubaan kedua tunjuk amaran semula")
	var gen_awal: int = int(kilang.get("_gen_pesan"))
	for i in 6:
		_letak_kapal(kapal_luar, Vector2(0.0, 68.0 + float(i % 2)))
		await _tunggu(100)
	_semak(int(kilang.get("_gen_pesan")) == gen_awal and _ada_amaran(),
		"sp4: gerakan kecil dalam zon tidak reset/ulang amaran")
	await _tunggu(2500)
	_semak(not _ada_amaran(), "sp5: amaran cubaan kedua tetap hilang sendiri")

	# 3) Keluar kenderaan -> amaran terus dibersihkan.
	await _cubaan_baru()
	_semak(_ada_amaran(), "sp6: amaran keluar sebelum ujian keluar kenderaan")
	pemain.remove_from_group("DalamKapal")
	pemain.set_meta("dalam_kapal", false)
	await _tunggu(120)
	_semak(not _ada_amaran(), "sp7: keluar kenderaan padam amaran")

	# 4) Masuk kenderaan dan cubaan baharu, kemudian pergi jauh -> padam dan
	# tidak hidup semula bila pemain kembali dekat tanpa cubaan baharu.
	pemain.add_to_group("DalamKapal")
	pemain.set_meta("dalam_kapal", true)
	_letak_kapal(kapal_luar, Vector2(260.0, 0.0))
	await _tunggu(120)
	_letak_kapal(kapal_luar, Vector2(0.0, 70.0))
	await _tunggu(150)
	_semak(_ada_amaran(), "sp8: amaran keluar untuk ujian pemain jauh")
	pemain.global_position = kilang.global_position + Vector2(500.0, 0.0)
	await _tunggu(120)
	_semak(not _ada_amaran(), "sp9: pemain pergi jauh padam amaran")
	pemain.global_position = kilang.global_position + Vector2(0.0, 76.0)
	await _tunggu(350)
	_semak(not _ada_amaran(), "sp10: amaran lama tidak hidup semula bila pemain kembali dekat")

	# 5) Panel Player Inventory dibuka -> amaran tidak kekal di atas panel.
	await _cubaan_baru()
	_semak(_ada_amaran(), "sp11: amaran keluar sebelum ujian panel inventori")
	var inv_ui: Control = INVENTORI_UI.instantiate()
	add_child(inv_ui)
	await _tunggu(100)
	inv_ui.call("show_inventory")
	await _tunggu(120)
	_semak(inv_ui.visible and not _ada_amaran(),
		"sp12: panel Player Inventory dibuka -> amaran tidak kekal")
	inv_ui.queue_free()
	await _tunggu(100)

	# 6) Tukar scene/kilang -> kilang baharu tiada amaran lama.
	await _cubaan_baru()
	_semak(_ada_amaran(), "sp13: amaran keluar sebelum tukar scene/kilang")
	kilang.queue_free()
	await _tunggu(120)
	kilang = KILANG.instantiate()
	add_child(kilang)
	kilang.global_position = Vector2(900.0, 0.0)
	await _tunggu(150)
	var kotak2: Control = kilang.get("_kotak_pesan")
	var label2: Label = kilang.get("_pesan")
	_semak(kotak2 != null and not kotak2.visible and label2 != null and label2.text == "",
		"sp14: kilang/scene baharu tiada amaran lama")

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
