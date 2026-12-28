extends SceneTree

## Skrip luar permainan: jana PNG ikon berwarna + glow daripada PNG asal.
## Jalankan sekali sahaja (atau bila PNG sumber bertukar):
##   godot --headless --path . --script res://tools/jana_ikon_warna.gd
##
## Fail yang dijana:
##   scene/ui/ikon_kapal_biru.png      (butang Board)
##   scene/ui/ikon_kapal_oren.png      (butang Exit)
##   assets/ui/ikon_hp_biru.png        (ikon HP)
##   assets/ui/ikon_energy_biru.png    (ikon tenaga)
##   scene/ui/ikon_pemain_biru.png     (tab Player Inventory)
##   scene/ui/ikon/butang_inventori_biru.png (butang Inventory HUD kanan)

const IkonWarna := preload("res://scene/ui/IkonWarna.gd")


func _init() -> void:
	call_deferred("_jalan")


func _jalan() -> void:
	var kapal: Texture2D = load("res://scene/level_3/build_system/Spaceship/spaceship.png")
	var hp: Texture2D = load("res://assets/ui/ikon_hp.png")
	var tenaga: Texture2D = load("res://assets/ui/ikon_energy.png")
	var pemain: Texture2D = load("res://scene/astro/base_state_player.png")
	var inventori: Texture2D = load("res://scene/Inventory/Image_442.png")

	_simpan(kapal, IkonWarna.BIRU, "res://scene/ui/ikon_kapal_biru.png")
	_simpan(kapal, IkonWarna.OREN, "res://scene/ui/ikon_kapal_oren.png")
	_simpan(hp, IkonWarna.BIRU, "res://assets/ui/ikon_hp_biru.png")
	_simpan(tenaga, IkonWarna.BIRU, "res://assets/ui/ikon_energy_biru.png")
	_simpan(pemain, IkonWarna.BIRU, "res://scene/ui/ikon_pemain_biru.png")
	_simpan(inventori, IkonWarna.BIRU, "res://scene/ui/ikon/butang_inventori_biru.png")
	# Ikon perabot untuk prompt HUD kanan: dijana sekali di sini supaya
	# permainan tidak terhenti sekejap semasa menjana glow 512x512 di runtime.
	var perabot: Dictionary = {
		"smelter": "res://scene/level_3/build_system/smelter/smelter_sprite.png",
		"kitchen": "res://scene/level_3/build_system/kitchen_table/Image_423.png",
		"fabricator": "res://scene/level_3/build_system/fabricator/Image_873.png",
		"storage": "res://scene/level_3/build_system/storage/StorageIcon.svg",
		"charging": "res://scene/level_3/build_system/ChargingStation/ChargingStation.png",
		"inverter": "res://scene/level_3/build_system/PowerInverter/Image_127.png",
		"solar": "res://scene/level_3/build_system/SolarModule/Image_43.png",
		"research": "res://scene/level_3/build_system/research_table/Image_334.png",
		"turret": "res://scene/level_3/build_system/turret/TurretIcon.png",
		"factory": "res://scene/level_3/build_system/SpaceFactory/spac_factory_icon.png",
	}
	for kunci in perabot:
		var sumber_p: Texture2D = load(str(perabot[kunci]))
		_simpan(sumber_p, IkonWarna.BIRU, "res://scene/ui/ikon/perabot_%s_biru.png" % kunci)
	quit(0)


func _simpan(sumber: Texture2D, warna: Color, laluan: String) -> void:
	if sumber == null:
		print("GAGAL  tekstur sumber tiada: ", laluan)
		return
	var teks: Texture2D = IkonWarna.jana(sumber, warna)
	var img: Image = teks.get_image()
	var ralat: int = img.save_png(laluan)
	if ralat != OK:
		print("GAGAL  simpan ", laluan, " (kod ", ralat, ")")
		return
	print("SIMPAN  ", laluan, "  ", img.get_width(), "x", img.get_height())
