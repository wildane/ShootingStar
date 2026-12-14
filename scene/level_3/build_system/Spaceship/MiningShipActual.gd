extends "res://scene/level_3/build_system/Spaceship/SpaceshipActual.gd"

## Kapal lombong (2x2 tile).
##
## Logik SAMA dengan kapal kecil: gerak, tenaga, HP, boarding, keluar kapal,
## inventori kapal dan bina di kilang. Semua itu diwarisi daripada
## SpaceshipActual.gd; fail ini hanya menukar tiga perkara:
##   1. PNG sendiri (badan kapal dengan gerudi di hadapan).
##   2. Tiada senjata: tiada menara rail gun, tiada peluru, tiada tembakan.
##   3. Butang rail gun diganti dengan butang "Mining Tool".
##
## Bila Mining Tool hidup, kapal melombong objek lombong yang dekat (meteorit
## dan batu lombong). Mayat mob, mob hidup dan binaan TIDAK boleh dilombong.
## Hasil masuk inventori kapal itu sendiri (simpanan kapal).

## PNG kapal lombong: badan perak, jalur oren dan gerudi di hadapan.
const TEKSTUR_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/mining_ship.png")
## PNG kapal lombong rosak: badan gelap, lubang dan percikan oren.
const TEKSTUR_LOMBONG_ROSAK := preload("res://scene/level_3/build_system/Spaceship/MiningShip_rosak.png")
## Ikon butang Mining Tool: gerudi sian dengan glow biru.
const IKON_ALAT_LOMBONG := preload("res://scene/ui/mining_tool_icon.png")
const WARNA_ALAT_LOMBONG := Color(0.37, 0.83, 1.0, 1.0)

## Kumpulan objek yang boleh dilombong. "Meteorit" = meteorit yang hanyut,
## "BatuLombong" = batu, bijih, kristal tenaga dan serpihan kapal di biome.
## Mayat mob ada kumpulan sendiri ("Mayat") dan TIDAK disenaraikan di sini.
const KUMPULAN_LOMBONG: Array[String] = ["Meteorit", "BatuLombong"]

@export_group("Alat Melombong")
## Jarak dekat dari pusat kapal ke pusat objek lombong (px). Objek di luar
## jarak ini tidak dilombong.
@export var jarak_lombong: float = 64.0
## Selang antara dua ketukan gerudi (saat). Meteorit projek ini menerima satu
## ketukan setiap 1.0 saat semasa pemain melombong, jadi 0.6 saat menjadikan
## kapal lombong lebih pantas sedikit.
@export var sela_lombong: float = 0.6
## HP objek yang ditolak setiap ketukan.
@export var kerosakan_lombong: int = 1

var _butang_lombong: Button = null
## Mining Tool hidup atau mati. Butang toggle mengubah nilai ini.
var _alat_aktif: bool = false
## Keadaan butang terakhir supaya gaya tidak dibina semula tiap bingkai.
var _ui_alat: bool = false
## Objek lombong yang sedang diketuk gerudi.
var _sasaran_lombong: Node2D = null
var _masa_lombong: float = 0.0

# ----------------------------------------------------------
# Rupa: PNG sendiri
# ----------------------------------------------------------
func _tekstur_kapal() -> Texture2D:
	return TEKSTUR_LOMBONG


func _tekstur_rosak() -> Texture2D:
	return TEKSTUR_LOMBONG_ROSAK


## Kapal lombong tiada senjata: tiada menara rail gun dibina langsung.
func _bina_menara() -> void:
	_menara.clear()

# ----------------------------------------------------------
# BUTANG MINING TOOL (ganti butang rail gun)
# ----------------------------------------------------------
## Butang ini diletak di tempat yang SAMA seperti ikon turret kapal kecil,
## iaitu dalam lajur butang sisi di bawah ikon Exit dan ikon inventori kapal.
func _buat_butang_senjata(kolum: VBoxContainer) -> void:
	_butang_lombong = _buat_butang("ButangMiningTool", IKON_ALAT_LOMBONG)
	_butang_lombong.tooltip_text = "Mining Tool"
	_butang_lombong.visible = false
	_butang_lombong.pressed.connect(_togol_alat_lombong)
	kolum.add_child(_butang_lombong)


func _segarkan_butang_senjata() -> void:
	_ui_alat = _alat_aktif
	if _butang_lombong == null or not is_instance_valid(_butang_lombong):
		return
	_butang_lombong.visible = _dipandu and not _rosak
	_butang_lombong.tooltip_text = "Mining Tool: on" if _alat_aktif else "Mining Tool: off"
	_letak_gaya(_butang_lombong, WARNA_ALAT_LOMBONG, _alat_aktif)


func _senjata_ui_berubah() -> bool:
	return _alat_aktif != _ui_alat


func _matikan_senjata() -> void:
	_alat_aktif = false
	_ui_alat = false
	_sasaran_lombong = null
	_masa_lombong = 0.0


## Alat dimatikan bila pemain keluar dari kapal, sama seperti rail gun berhenti.
func _senjata_dilepas() -> void:
	_alat_aktif = false
	_sasaran_lombong = null
	_masa_lombong = 0.0


func _togol_alat_lombong() -> void:
	_alat_aktif = not _alat_aktif
	if not _alat_aktif:
		_sasaran_lombong = null
		_masa_lombong = 0.0
	_segarkan_butang()
	if _alat_aktif:
		Sfx.mainkan("railgun_on", -6.0)
	else:
		Sfx.mainkan("railgun_off", -6.0)

# ----------------------------------------------------------
# MELOMBONG
# ----------------------------------------------------------
## Setiap bingkai fizik: cari objek lombong terdekat dalam jarak, kemudian
## ketuk gerudi setiap `sela_lombong` saat. Bila alat mati, tiada lombong.
func _kemas_kini_senjata(delta: float) -> void:
	if not _alat_aktif or _rosak:
		_sasaran_lombong = null
		_masa_lombong = 0.0
		return
	var calon := _cari_bahan_lombong()
	if calon != _sasaran_lombong:
		_sasaran_lombong = calon
		_masa_lombong = 0.0
	if _sasaran_lombong == null or not is_instance_valid(_sasaran_lombong):
		_sasaran_lombong = null
		return
	_masa_lombong += delta
	while _masa_lombong >= sela_lombong and is_instance_valid(_sasaran_lombong):
		_masa_lombong -= sela_lombong
		_ketuk_sasaran()


## Objek lombong terdekat dalam jarak_lombong. Hanya kumpulan lombong yang
## disemak, jadi mob hidup dan mayat mob tidak pernah jadi sasaran.
func _cari_bahan_lombong() -> Node2D:
	var terdekat: Node2D = null
	var jarak_terdekat: float = jarak_lombong
	for kumpulan in KUMPULAN_LOMBONG:
		for calon in get_tree().get_nodes_in_group(kumpulan):
			if calon == null or not is_instance_valid(calon) or not (calon is Node2D):
				continue
			if (calon as Node).is_queued_for_deletion():
				continue
			# Mayat dan mob tidak boleh dilombong (peringkat keselamatan).
			if calon.is_in_group("Mayat") or calon.is_in_group("enemy"):
				continue
			if not ("hp" in calon):
				continue
			var jarak: float = global_position.distance_to((calon as Node2D).global_position)
			if jarak <= jarak_terdekat:
				jarak_terdekat = jarak
				terdekat = calon
	return terdekat


## Satu ketukan gerudi: tolak HP objek, tunjuk retak/kilat, dan beri hasil.
## Bila HP habis, objek pecah dan hilang.
func _ketuk_sasaran() -> void:
	var sasaran := _sasaran_lombong
	if sasaran == null or not is_instance_valid(sasaran):
		_sasaran_lombong = null
		return
	var baki: int = int(sasaran.get("hp")) - kerosakan_lombong
	sasaran.set("hp", maxi(baki, 0))
	# Objek lombong sedia ada lukis retak dan kilat dalam kaedah sendiri.
	if sasaran.has_method("_kemas_kini_keretakan"):
		sasaran.call("_kemas_kini_keretakan")
	if sasaran.has_method("_kilat"):
		sasaran.call("_kilat")
	Sfx.mainkan_di("lombong", sasaran.global_position, -4.0)
	_beri_hasil(sasaran)
	if baki > 0:
		return
	# Objek pecah: meteorit guna destroy(), batu lombong guna hancur().
	var titik: Vector2 = sasaran.global_position
	if sasaran.has_method("destroy"):
		sasaran.call("destroy")
	elif sasaran.has_method("hancur"):
		sasaran.call("hancur")
	_sasaran_lombong = null
	_masa_lombong = 0.0
	DropComponent.tunjuk_popup_terapung(null, "Batu pecah", titik, self)


## Hasil lombong masuk inventori KAPAL ini, bukan beg pemain. Item dipilih
## daripada DropComponent objek itu, sama jadual dengan lombong pemain.
func _beri_hasil(sasaran: Node) -> void:
	var data := _pilih_drop(sasaran)
	if data.is_empty():
		return
	var banyak: int = tambah_simpanan(data, 1)
	if banyak <= 0:
		return
	var ikon = data.get("ikon")
	DropComponent.tunjuk_popup_terapung(ikon, "+1 %s" % str(data.get("nama", "Item")),
		(sasaran as Node2D).global_position, self)


## Pilih satu item daripada DropComponent objek lombong, ikut peratus drop
## yang sama seperti lombong pemain. Pulangan {} bila objek tiada drop
## (contoh batu lombok biome yang memang tiada item).
func _pilih_drop(sasaran: Node) -> Dictionary:
	var komponen: Node = sasaran.find_child("DropComponent", true, false)
	if komponen == null:
		return {}
	var senarai: Array = komponen.get("drop_scenes")
	if senarai == null or senarai.is_empty():
		return {}
	var peratus: Array = komponen.get("drop_percentages")
	var jumlah: float = 0.0
	for i in senarai.size():
		jumlah += float(peratus[i]) if i < peratus.size() else 10.0
	var baling: float = randf() * jumlah
	var jalan: float = 0.0
	var pilih: PackedScene = null
	for i in senarai.size():
		jalan += float(peratus[i]) if i < peratus.size() else 10.0
		if baling <= jalan:
			pilih = senarai[i]
			break
	if pilih == null:
		pilih = senarai[0]
	if pilih == null:
		return {}
	var barang = pilih.instantiate()
	if barang == null:
		return {}
	var data := {
		"id": str(barang.get("id_barang")),
		"nama": str(barang.get("nama_barang")),
		"ikon": barang.get("ikon_barang"),
		"scene_path": pilih.resource_path,
	}
	barang.free()
	if data["id"].is_empty():
		return {}
	return data
