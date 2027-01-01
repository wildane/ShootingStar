extends Node

## Ujian simpan/muat pemain_karakter.json dengan backup .bak:
## - fail sah menghasilkan backup .bak
## - fail utama kosong ({}) atau rosak dipulihkan daripada .bak
## - simpan senarai kosong ditolak dan fail sah tidak berubah
## - simpan akaun baharu mengemas kini main dan .bak bersama
## Jalankan dengan XDG_DATA_HOME sementara (contoh /tmp/...) supaya data sebenar
## pengguna tidak disentuh. Ujian ini enggan berjalan jika user:// bukan /tmp.

const ServerRef := preload("res://server/server_teras.gd")
const FAIL := "user://pemain_karakter.json"
const FAIL_BAK := "user://pemain_karakter.json.bak"

var lulus: bool = true

func _ready() -> void:
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tulis(p: String, teks: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		_semak(false, "tulis ujian gagal: %s" % p)
		return
	f.store_string(teks)
	f.close()

func _baca_teks(p: String) -> String:
	if not FileAccess.file_exists(p):
		return ""
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var teks := f.get_as_text()
	f.close()
	return teks

func _baca_json(p: String) -> Dictionary:
	var data = JSON.parse_string(_baca_teks(p))
	return data if typeof(data) == TYPE_DICTIONARY else {}

func _profil(nama: String) -> Dictionary:
	return {
		"nama_pemain": nama, "jantina": "lelaki",
		"warna_kulit": 1, "warna_rambut": 2, "gaya_rambut": 87,
	}

func _nama_akaun(data: Dictionary, email: String) -> String:
	var v = data.get(email, {})
	if typeof(v) != TYPE_DICTIONARY:
		return ""
	return str((v as Dictionary).get("nama_pemain", ""))

func _jalan() -> void:
	var dir_user := ProjectSettings.globalize_path("user://")
	if not dir_user.begins_with("/tmp/"):
		_semak(false, "XDG_DATA_HOME mesti di /tmp (user:// = %s)" % dir_user)
		print("HASIL_KARAKTER_BACKUP=GAGAL")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir_user)
	for p in [FAIL, FAIL_BAK, FAIL + ".tmp", FAIL_BAK + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	var awal := {"wildane@gmail.com": _profil("monyet")}
	_tulis(FAIL, JSON.stringify(awal))

	# 1) Muat fail sah lama -> backup .bak dicipta dan akaun kekal.
	var s := ServerRef.new()
	s._muat_karakter()
	var p1 = s._karakter_untuk_email("wildane@gmail.com")
	_semak(s._karakter_klien.size() == 1 and typeof(p1) == TYPE_DICTIONARY
		and str((p1 as Dictionary).get("nama_pemain", "")) == "monyet"
		and _nama_akaun(_baca_json(FAIL), "wildane@gmail.com") == "monyet"
		and _nama_akaun(_baca_json(FAIL_BAK), "wildane@gmail.com") == "monyet",
		"K1: muat fail sah mengekalkan akaun dan mencipta backup .bak")

	# 2) Fail utama kosong {} -> dipulihkan daripada .bak.
	_tulis(FAIL, "{}")
	var s2 := ServerRef.new()
	s2._muat_karakter()
	_semak(s2._karakter_klien.size() == 1
		and _nama_akaun(_baca_json(FAIL), "wildane@gmail.com") == "monyet"
		and _nama_akaun(_baca_json(FAIL_BAK), "wildane@gmail.com") == "monyet",
		"K2: fail utama kosong {} dipulihkan daripada backup tanpa kehilangan akaun")

	# 3) Fail utama rosak -> dipulihkan daripada .bak.
	_tulis(FAIL, "{ini bukan json")
	var s3 := ServerRef.new()
	s3._muat_karakter()
	_semak(s3._karakter_klien.size() == 1
		and _nama_akaun(_baca_json(FAIL), "wildane@gmail.com") == "monyet",
		"K3: fail utama rosak dipulihkan daripada backup")

	# 4) Simpan senarai kosong ditolak; main dan .bak tidak berubah.
	var main_sebelum := _baca_teks(FAIL)
	var bak_sebelum := _baca_teks(FAIL_BAK)
	var s4 := ServerRef.new()
	s4._karakter_klien.clear()
	var berjaya := bool(s4._simpan_karakter())
	_semak(not berjaya and _baca_teks(FAIL) == main_sebelum
		and _baca_teks(FAIL_BAK) == bak_sebelum,
		"K4: simpan senarai kosong ditolak dan fail sedia ada tidak ditimpa")

	# 5) Akaun baharu disimpan ke main dan .bak; pulih membawa kedua-duanya.
	var s5 := ServerRef.new()
	s5._muat_karakter()
	s5._karakter_klien["kedua@shootingstar.test"] = _profil("kedua")
	_semak(bool(s5._simpan_karakter())
		and s5._karakter_klien.size() == 2
		and _nama_akaun(_baca_json(FAIL), "wildane@gmail.com") == "monyet"
		and _nama_akaun(_baca_json(FAIL), "kedua@shootingstar.test") == "kedua"
		and _nama_akaun(_baca_json(FAIL_BAK), "kedua@shootingstar.test") == "kedua",
		"K5: simpan akaun baharu mengemas kini main dan backup bersama")
	_tulis(FAIL, "{}")
	var s6 := ServerRef.new()
	s6._muat_karakter()
	_semak(s6._karakter_klien.size() == 2
		and _nama_akaun(_baca_json(FAIL), "wildane@gmail.com") == "monyet"
		and _nama_akaun(_baca_json(FAIL), "kedua@shootingstar.test") == "kedua",
		"K6: pulih daripada backup mengekalkan semua akaun terkini")

	s.free()
	s2.free()
	s3.free()
	s4.free()
	s5.free()
	s6.free()
	print("HASIL_KARAKTER_BACKUP=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)
