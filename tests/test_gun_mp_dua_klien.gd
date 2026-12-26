extends Node

## Ujian headless MP dua klien: penembak menembak mob ujian, pemerhati mesti
## nampak peluru visual bergerak dari muncung pistol dan kesan hit/HP mob.
## Menjalankan server + dua proses klien (NetworkManager satu sambungan setiap
## proses), kemudian mengesahkan laporan JSON kedua-dua klien.

const DATA_DIR := "/tmp/ss_gun_mp_dua_test"
const DIR_LAPOR := DATA_DIR + "/laporan"
const PORT := 8899
const PORT_ENET := 8898
const ID_GUN := "item_0043"
const IKON_GUN := "res://scene/Item/0043Pistol/Image_pistol.png"
const SCENE_GUN := "res://scene/Item/0043Pistol/0043Pistol.tscn"

var lulus: bool = true
var _pid_server: int = -1
var _pid_a: int = -1
var _pid_b: int = -1


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _dir_data() -> String:
	return DATA_DIR + "/godot/app_userdata/ShootingStar"


func _entri_gun() -> Dictionary:
	var tex: Texture2D = load(IKON_GUN) as Texture2D if ResourceLoader.exists(IKON_GUN) else null
	return {
		"id": ID_GUN, "nama": "Basic EVA Blaster", "ikon": tex, "ikon_path": IKON_GUN,
		"scene_path": SCENE_GUN, "kuantiti": 1,
	}


func _tulis_fixture() -> void:
	var dir := _dir_data()
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.make_dir_recursive_absolute(DIR_LAPOR)
	var data := {
		"penembak@shootingstar.test": [_entri_gun(), _entri_gun()],
		"pemerhati@shootingstar.test": [],
	}
	var f := FileAccess.open(dir + "/pemain_inventori.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func _mula_server() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_pid_server = OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://server/server.tscn", "--", "--port=%d" % PORT,
		"--enet-port=%d" % PORT_ENET, "--seed=12345", "--grace-putus=1.0",
		"--uji-mob-gun",
	]), false)


func _mula_klien(peranan: String, email: String, url: String) -> int:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var lapor := DIR_LAPOR + "/%s.json" % peranan
	return OS.create_process("env", PackedStringArray([
		"XDG_DATA_HOME=" + DATA_DIR, exe, "--headless", "--path", proj,
		"res://tests/klien_mp_dua.tscn", "--",
		"--peranan=" + peranan, "--email=" + email,
		"--lapor=" + lapor, "--dir=" + DIR_LAPOR, "--url=" + url,
	]), false)


func _baca_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _proses_masih_hidup(pid: int) -> bool:
	if pid <= 0:
		return false
	return OS.is_process_running(pid)


func _semak_klien(laporan: Dictionary, label: String) -> void:
	var hasil: Dictionary = laporan.get("hasil", {}) if typeof(laporan.get("hasil", {})) == TYPE_DICTIONARY else {}
	_semak(bool(laporan.get("sambung", false)), "%s1: klien sambung dan muat level MP" % label)
	_semak(bool(laporan.get("ok", false)), "%s2: laporan klien lulus" % label)
	_semak(int(hasil.get("bil_peluru", 0)) >= 2,
		"%s3: dua peluru visual pistol dicipta (%d)" % [label, int(hasil.get("bil_peluru", 0))])
	_semak(bool(hasil.get("dua_muncung", false)),
		"%s3b: dua peluru keluar dari dua muncung pistol serentak" % label)
	_semak(bool(hasil.get("semua_ok", false)),
		"%s4: peluru kelihatan, bergerak dari muncung ke arah mob, dan berhenti selepas kena" % label)
	_semak(int(hasil.get("gun_hit", 0)) >= 2 and int(hasil.get("hp_musuh", 99)) <= 18,
		"%s5: kesan hit diterima dan HP mob turun (%d hit, HP %d)" % [
			label, int(hasil.get("gun_hit", 0)), int(hasil.get("hp_musuh", 99))])
	_semak(bool(hasil.get("damage_number", false)) and bool(hasil.get("hp_label", false)),
		"%s6: nombor damage dan bar HP mob dipaparkan" % label)
	var peluru: Array = hasil.get("peluru", []) if typeof(hasil.get("peluru", [])) == TYPE_ARRAY else []
	if not peluru.is_empty():
		var p: Dictionary = peluru[0]
		_semak(bool(p.get("visible_ok", false)) and bool(p.get("script_ok", false))
				and bool(p.get("parent_ok", false)) and bool(p.get("dekat_muncung", false))
				and bool(p.get("arah_ok", false)) and bool(p.get("removed", false))
				and float(p.get("max_move", 0.0)) > 3.0,
			"%s7: butiran peluru visual pertama betul (gerak %.1f px, mula %s, akhir %s)" % [
				label, float(p.get("max_move", 0.0)), str(p.get("start", [])), str(p.get("last", []))])


func _jalan() -> void:
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	_tulis_fixture()
	_mula_server()
	await _tunggu(8000)
	var url := "ws://127.0.0.1:%d" % PORT
	_pid_b = _mula_klien("pemerhati", "pemerhati@shootingstar.test", url)
	await _tunggu(800)
	_pid_a = _mula_klien("penembak", "penembak@shootingstar.test", url)
	var path_a := DIR_LAPOR + "/penembak.json"
	var path_b := DIR_LAPOR + "/pemerhati.json"
	var siap: bool = await _tunggu_syarat_files(path_a, path_b, 35000)
	await _tunggu(500)
	if _proses_masih_hidup(_pid_a):
		OS.kill(_pid_a)
	if _proses_masih_hidup(_pid_b):
		OS.kill(_pid_b)
	if _proses_masih_hidup(_pid_server):
		OS.kill(_pid_server)
	var rep_a := _baca_json(path_a)
	var rep_b := _baca_json(path_b)
	print("LAPORAN A=" + JSON.stringify(rep_a))
	print("LAPORAN B=" + JSON.stringify(rep_b))
	_semak(siap and not rep_a.is_empty() and not rep_b.is_empty(),
		"MP1: kedua-dua klien melaporkan keputusan")
	_semak_klien(rep_a, "A")
	_semak_klien(rep_b, "B")
	OS.execute("rm", PackedStringArray(["-rf", DATA_DIR]))
	print("MOD=MP2 LULUS=%s" % str(lulus).to_lower())
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _tunggu_syarat_files(pa: String, pb: String, ms: int) -> bool:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		if FileAccess.file_exists(pa) and FileAccess.file_exists(pb):
			return true
		await get_tree().process_frame
	return FileAccess.file_exists(pa) and FileAccess.file_exists(pb)


func _ready() -> void:
	call_deferred("_jalan")
