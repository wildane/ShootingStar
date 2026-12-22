extends Node2D

## Ujian headless: compass penanda kekal kelihatan dan berpindah ke child kapal
## semasa pemain menaiki kapal (SP dan laluan klien MP), kemudian kembali ke
## child pemain selepas turun. Gaya/saiz compass tidak berubah.

const SKRIP_PETA := preload("res://scene/ui/MapOverlay.gd")
const SKRIP_KOMPAS := preload("res://scene/ui/KompasPenanda.gd")
const ADEGAN_KAPAL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const FAIL_PENANDA := "user://pemain_penanda.json"

var lulus: bool = true
var _peta: CanvasLayer = null
var _pemain: CharacterBody2D = null
var _kapal: Node2D = null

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

func _buat_pemain(nama: String) -> CharacterBody2D:
	var pemain := CharacterBody2D.new()
	pemain.name = nama
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var spr := Sprite2D.new()
	spr.name = "SpriteAngkasa"
	pemain.add_child(spr)
	add_child(pemain)
	pemain.global_position = Vector2(141.0, 250.0)
	return pemain

func _ada_kompas_di(induk: Node) -> bool:
	if not is_instance_valid(_peta):
		return false
	var k = _peta.get("_kompas")
	return is_instance_valid(k) and k is Node2D and _peta.kompas_aktif() \
		and (k as Node2D).get_parent() == induk and (k as Node2D).visible

func _jalan() -> void:
	await get_tree().process_frame
	NetworkManager.aktif = false
	if FileAccess.file_exists(FAIL_PENANDA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_PENANDA))

	# --- SP: naik kapal sebenar ---
	_peta = SKRIP_PETA.new()
	add_child(_peta)
	_pemain = _buat_pemain("PemainSP")
	_kapal = ADEGAN_KAPAL.instantiate()
	add_child(_kapal)
	_kapal.global_position = _pemain.global_position
	await get_tree().process_frame
	await get_tree().process_frame
	_peta.set("_pemain", _pemain)
	_peta.call("tetapkan_penanda", Vector2(320.0, 250.0))
	await get_tree().process_frame

	_semak(_ada_kompas_di(_pemain), "K1: compass anak pemain sebelum naik kapal")
	var kompas_awal = _peta.get("_kompas")
	_semak(kompas_awal.get_script() == SKRIP_KOMPAS and SKRIP_KOMPAS.JEJARI == 7.0
		and int(kompas_awal.z_index) == 108 and not bool(kompas_awal.z_as_relative),
		"K2: gaya, saiz dan lapisan compass kekal")
	_semak(not NetworkManager.aktif, "K3: compass berjalan client-side tanpa sesi server")

	_kapal.call("_naik")
	await _tunggu(450)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(bool(_kapal.call("dipandu")) and not _pemain.visible,
		"K4: pemain menaiki kapal dan badan pemain disembunyikan")
	_semak(_ada_kompas_di(_kapal), "K5: compass kekal kelihatan sebagai anak kapal dalam SP")
	var pos_kapal: Vector2 = (_peta.get("_kompas") as Node2D).position
	_semak(pos_kapal.y < 0.0, "K6: compass diletak di atas kapal (y negatif)")
	_semak(_kapal.has_node("KompasPenanda"), "K7: nod KompasPenanda berada di bawah kapal")

	# Kapal berputar: compass mesti tetap nampak.
	var badan = _kapal.get("_badan")
	if badan is Node2D:
		(badan as Node2D).rotation = PI * 0.5
	await get_tree().process_frame
	_semak(_ada_kompas_di(_kapal), "K8: compass kekal kelihatan selepas kapal berputar")
	if badan is Node2D:
		(badan as Node2D).rotation = 0.0
	await get_tree().process_frame

	_kapal.call("_keluar")
	await _tunggu(450)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not bool(_kapal.call("dipandu")) and _pemain.visible,
		"K9: pemain turun kapal dan badan pemain kelihatan semula")
	_semak(_ada_kompas_di(_pemain), "K10: compass kembali menjadi anak pemain selepas turun")

	_peta.queue_free()
	_kapal.queue_free()
	_pemain.queue_free()
	await _tunggu(80)

	# --- MP: laluan klien yang sama, kapal tempatan dipandu melalui state server ---
	_peta = SKRIP_PETA.new()
	add_child(_peta)
	_pemain = _buat_pemain("PemainMP")
	_kapal = ADEGAN_KAPAL.instantiate()
	_kapal.set_meta("id_server", 7)
	_kapal.set_meta("snap_kapal", true)
	add_child(_kapal)
	_kapal.global_position = _pemain.global_position
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	await get_tree().process_frame
	await get_tree().process_frame
	_peta.set("_pemain", _pemain)
	_peta.call("tetapkan_penanda", Vector2(320.0, 250.0))
	await get_tree().process_frame
	_semak(_ada_kompas_di(_pemain), "K11: MP: compass anak pemain sebelum masuk kapal")

	# Snapshot server menetapkan penunggang kepada pemain tempatan.
	_kapal.call("pakai_state_kapal_server", {
		"id": 7, "x": _pemain.global_position.x, "y": _pemain.global_position.y,
		"rot": 0.0, "vx": 0.0, "vy": 0.0, "rv": 0.0, "penunggang": "1",
		"nama": "Uji", "pemilik": "1", "hp": 100.0, "hp_maks": 100.0,
		"tenaga": 100.0, "tenaga_maks": 100.0, "simpanan": [], "upgrade": {},
	})
	await _tunggu(120)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(bool(_kapal.call("dipandu")) and _ada_kompas_di(_kapal),
		"K12: MP: compass kekal kelihatan sebagai anak kapal tempatan")
	_semak(_kapal.has_node("KompasPenanda") and not _pemain.has_node("KompasPenanda"),
		"K13: MP: compass tidak lagi di bawah pemain yang disembunyikan")

	# Buka/tutup map semasa dalam kapal: compass sorok bila map buka, kembali atas kapal.
	_peta.call("buka", null, null, null, Vector2.ZERO, _pemain)
	await get_tree().process_frame
	_semak(not bool(_peta.call("kompas_aktif")), "K14: MP: compass tersorok semasa map dibuka")
	_peta.call("tutup")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_ada_kompas_di(_kapal), "K15: MP: compass kembali di atas kapal selepas map ditutup")

	NetworkManager.aktif = false
	NetworkManager.user_id = ""
	_peta.queue_free()
	_kapal.queue_free()
	_pemain.queue_free()
	await _tunggu(80)
	if FileAccess.file_exists(FAIL_PENANDA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_PENANDA))
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
