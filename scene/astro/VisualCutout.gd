extends Node2D

## Sistem visual cut-out (fasa kepala sahaja).
## Mod ini aktif secara lalai untuk semua pemain (SP/MP). Hanya CutKepala
## dipaparkan: helmet Aurora bila item kepala dipakai, atau kepala variasi
## pilihan pemain (lalai 87) untuk kedua-dua jantina. Bahagian badan, bahu,
## kasut, backpack dan api jetpack tidak dipaparkan lagi. Meta "gaya_cutout"
## = false memulihkan mod frame-swap lama (AuroraVisual) untuk perbandingan.
## Visual sahaja: tiada logik gerakan, kelajuan, lombong, harvest, HP atau
## inventory diubah.

const DefRef := preload("res://scene/astro/DefinisiPeralatan.gd")
const SKRIP_JETPACK := preload("res://scene/astro/JetpackAurora.gd")
const ProfilPemainRef := preload("res://scene/ui/ProfilPemain.gd")
const SHADER_WARNA_KEPALA := preload("res://scene/ui/warna_kepala.gdshader")

const T_KEPALA_LELAKI: Texture2D = preload("res://assets/aurora/cutout/kepala_lelaki.png")
const T_KEPALA_PEREMPUAN: Texture2D = preload("res://assets/aurora/cutout/kepala_perempuan.png")
const T_HELMET: Texture2D = preload("res://assets/aurora/cutout/helmet.png")
const T_BADAN: Texture2D = preload("res://assets/aurora/cutout/badan.png")
const T_BAHU_KIRI: Texture2D = preload("res://assets/aurora/cutout/bahu_kiri.png")
const T_BAHU_KANAN: Texture2D = preload("res://assets/aurora/cutout/bahu_kanan.png")
const T_KASUT_KIRI: Texture2D = preload("res://assets/aurora/cutout/kasut_kiri.png")
const T_KASUT_KANAN: Texture2D = preload("res://assets/aurora/cutout/kasut_kanan.png")
const T_BACKPACK: Texture2D = preload("res://assets/aurora/cutout/backpack.png")
const T_API_KECIL: Texture2D = preload("res://assets/aurora/cutout/api_kecil.png")
const T_API_BESAR: Texture2D = preload("res://assets/aurora/cutout/api_besar.png")
## Kepala variasi lalai (lelaki dan perempuan).
const KEPALA_LALAI: int = 87
## Sepuluh kepala variasi (rambut + muka sekali, PNG lutsinar).
const KEPALA_VARIASI: Dictionary = {
	81: preload("res://assets/aurora/cutout/kepala_variasi/kepala_81.png"),
	82: preload("res://assets/aurora/cutout/kepala_variasi/kepala_82.png"),
	83: preload("res://assets/aurora/cutout/kepala_variasi/kepala_83.png"),
	84: preload("res://assets/aurora/cutout/kepala_variasi/kepala_84.png"),
	85: preload("res://assets/aurora/cutout/kepala_variasi/kepala_85.png"),
	86: preload("res://assets/aurora/cutout/kepala_variasi/kepala_86.png"),
	87: preload("res://assets/aurora/cutout/kepala_variasi/kepala_87.png"),
	88: preload("res://assets/aurora/cutout/kepala_variasi/kepala_88.png"),
	89: preload("res://assets/aurora/cutout/kepala_variasi/kepala_89.png"),
	90: preload("res://assets/aurora/cutout/kepala_variasi/kepala_90.png"),
}

## Pemetaan kanvas Aurora 1616x1584 ke bingkai sprite asal (sama seperti
## PengurusVisualPeralatan).
const SX: float = 0.2510431154381085
const SY: float = 0.2523219814241486
const AX: float = -2.593880389429763
const AY: float = -3.9411764705882316
const ANGKASA_W: float = 400.0
const ANGKASA_H: float = 450.0
const BASE_W: float = 400.0
const BASE_H: float = 330.0
const BASE_ANJAK: float = 120.5

## Rect setiap bahagian dalam kanvas 1616x1584 (satu gambar setiap bahagian).
const R_KEPALA_LELAKI := Rect2(316, 442, 963, 989)
const R_KEPALA_PEREMPUAN := Rect2(316, 442, 963, 993)
const R_HELMET := Rect2(316, 442, 963, 989)
## Kawasan kepala asas dalam kanvas 1616x1584; kepala variasi dimuatkan ke
## kawasan yang sama (niskala ikut saiz gambar, kekal nisbah aspek).
const R_KEPALA_VARIASI := Rect2(316, 442, 963, 989)
const R_BADAN := Rect2(270, 820, 1060, 680)
const R_BAHU_KIRI := Rect2(90, 736, 259, 391)
const R_BAHU_KANAN := Rect2(1255, 734, 273, 385)
const R_KASUT_KIRI := Rect2(276, 190, 308, 558)
const R_KASUT_KANAN := Rect2(1018, 190, 308, 558)
const R_BACKPACK := Rect2(298, 1110, 1100, 372)
## Rect api dalam bingkai 400x450 (kanan = api panjang + percikan).
const R_API_KECIL := Rect2(144, 331, 125, 39)
const R_API_BESAR := Rect2(126, 306, 161, 144)

const SUDUT_AYUN_KASUT: float = 22.0
const SKALA_API_IDLE: Array = [
	Vector2(1.0, 1.0), Vector2(1.06, 1.12), Vector2(0.94, 0.9), Vector2(1.04, 1.06),
]
const PUSING_API_IDLE: Array = [0.0, 4.0, -4.0, 2.0]
const SKALA_API_MOVE: Array = [
	Vector2(1.0, 1.05), Vector2(1.07, 0.9), Vector2(0.94, 1.14), Vector2(1.04, 0.97),
]
const PUSING_API_MOVE: Array = [0.0, 6.0, -6.0, 3.0]
const ANJAK_API_MOVE: Array = [
	Vector2.ZERO, Vector2(4.0, 0.0), Vector2(-4.0, 3.0), Vector2(2.0, -3.0),
]

var _spr: Dictionary = {}

## Z mutlak di atas PlatformSpawn (z 5), SpriteAlat/Lombong (z 11) dan
## SpriteBase/SpriteAngkasa (z 10). top_level tidak mewarisi z ibu bapa, jadi
## z mesti ditetapkan mutlak di sini supaya kepala tidak tertimbus platform.
const Z_KEPALA: int = 12

func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = Z_KEPALA
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bina_spr()

## top_level tidak mewarisi z pemain, jadi z mutlak cut-out mesti diangkat
## ikut z pemain. Pemain ID 0 di atas bumbung TheAquaHusk z 51 (bumbung z 50)
## memerlukan cut-out z 53 supaya kepala tidak tertimbus bumbung. Bila pemain
## di bawah bumbung/dalam (z asal 10), cut-out kekal Z_KEPALA (12).
func kemas_z_lapisan() -> void:
	var z_pemain: int = 0
	var ibu: Node = get_parent()
	if ibu != null and is_instance_valid(ibu):
		var pemain: Node = ibu.get_parent()
		if pemain is Node2D and is_instance_valid(pemain):
			z_pemain = (pemain as Node2D).z_index
	# Pemain atas bumbung (z 51) -> cut-out 53; dalam/luar biasa (z 10) -> 12.
	z_index = maxi(Z_KEPALA, z_pemain + 2)

func _bina_spr() -> void:
	if not _spr.is_empty():
		return
	# Urutan anak = urutan lukis (belakang ke depan).
	_spr_baru("CutBadan", T_BADAN)
	_spr_baru("CutBackpack", T_BACKPACK)
	_spr_baru("CutKasutKiri", T_KASUT_KIRI)
	_spr_baru("CutKasutKanan", T_KASUT_KANAN)
	_spr_baru("CutBahuKiri", T_BAHU_KIRI)
	_spr_baru("CutBahuKanan", T_BAHU_KANAN)
	_spr_baru("CutKepala", T_KEPALA_LELAKI)
	# Jetpack Aurora sebagai anak kepada sprite kepala (ikut kepala bergerak
	# dan berskala). Hanya kelihatan bila Basic EVA Jetpack dipakai.
	var jet: Sprite2D = SKRIP_JETPACK.new() as Sprite2D
	jet.name = "JetpackAurora"
	jet.visible = false
	var kepala := _spr.get("CutKepala") as Sprite2D
	if kepala != null:
		kepala.add_child(jet)
		# Lapisan rambut (anak CutKepala) untuk style berlapis; ikut transform
		# kepala dan dilukis selepas jetpack. Tersembunyi bagi kepala lama.
		var rambut := Sprite2D.new()
		rambut.name = "CutRambut"
		rambut.centered = true
		rambut.visible = false
		rambut.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		kepala.add_child(rambut)
		_spr["CutRambut"] = rambut
	_spr_baru("CutApi", T_API_KECIL)

func _spr_baru(nama: String, tex: Texture2D) -> void:
	var sp := Sprite2D.new()
	sp.name = nama
	sp.texture = tex
	sp.centered = true
	sp.visible = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(sp)
	_spr[nama] = sp

func spr(nama: String) -> Sprite2D:
	return _spr.get(nama) as Sprite2D

## Dipanggil oleh PengurusVisualPeralatan setiap bingkai bila mod cut-out aktif.
func kemas_kini() -> void:
	var ibu: Node = get_parent()
	if ibu == null or not is_instance_valid(ibu):
		visible = false
		return
	var pemain: Node = ibu.get_parent()
	if pemain == null or not is_instance_valid(pemain):
		visible = false
		return
	kemas_z_lapisan()
	var sumber = ibu.call("_sumber_state", pemain)
	if not (sumber is Sprite2D):
		visible = false
		return
	var spr_sumber: Sprite2D = sumber as Sprite2D
	var keadaan: String = str(ibu.call("_keadaan_semasa", pemain))
	var keluarga: String = str(ibu.call("_keluarga_semasa", pemain, keadaan, spr_sumber))
	var slots: Dictionary = {}
	var data_slot = ibu.call("get_slot_items") if ibu.has_method("get_slot_items") else {}
	if typeof(data_slot) == TYPE_DICTIONARY:
		slots = data_slot as Dictionary
	var angkasa: bool = str(spr_sumber.name).to_lower().contains("angkasa")
	var bingkai: int = maxi(spr_sumber.frame, 0)

	# Transform ikut sprite state aktif (sama seperti lapisan Aurora lama).
	global_position = spr_sumber.global_position
	global_rotation = spr_sumber.global_rotation
	var skala: Vector2 = spr_sumber.global_scale
	if spr_sumber.flip_h:
		skala.x = -skala.x
	if spr_sumber.flip_v:
		skala.y = -skala.y
	global_scale = skala
	visible = true

	var ada_head: bool = str(slots.get("head", "")) != ""

	# Fasa kepala sahaja: bahagian lain tidak dipaparkan. Kod lama dikekalkan
	# tetapi tidak digunakan untuk visual sekarang.
	for nama in ["CutBadan", "CutBahuKiri", "CutBahuKanan", "CutKasutKiri",
			"CutKasutKanan", "CutBackpack", "CutApi"]:
		var sp_lain: Sprite2D = _spr.get(nama) as Sprite2D
		if sp_lain != null:
			sp_lain.visible = false

	# Kepala: Helmet Aurora bila item kepala dipakai; jika tidak, style berlapis
	# (kulit + rambut) untuk profil baharu, atau kepala satu gambar lama untuk
	# save lama. Kepala variasi 81..90 kekal untuk pemain tanpa profil.
	var tex_kepala: Texture2D = KEPALA_VARIASI[KEPALA_LALAI] as Texture2D
	var rect_kepala: Rect2 = R_KEPALA_VARIASI
	var kepala_var: int = _kepala_sah(pemain.get_meta("kepala", 0))
	var gaya_mentah = pemain.get_meta("gaya_rambut", "")
	var gaya_lapisan: int = ProfilPemainRef.gaya_lapisan(gaya_mentah)
	var ada_lapisan: bool = gaya_lapisan != 0
	var gaya_teks: String = str(gaya_mentah).strip_edges().to_lower()
	var ada_profil_lama: bool = not ada_lapisan and gaya_teks != ""
	var ada_profil_rambut: bool = ada_lapisan and not ada_head
	if ada_head:
		tex_kepala = T_HELMET
		rect_kepala = R_HELMET
	elif ada_lapisan:
		var lapisan: Dictionary = ProfilPemainRef.lapisan_gaya(gaya_lapisan)
		tex_kepala = lapisan.get("kulit") as Texture2D
		rect_kepala = R_KEPALA_VARIASI
	elif ada_profil_lama:
		# Profil lama string "short"/"ponytail": kekal kepala satu gambar.
		tex_kepala = ProfilPemainRef.tekstur_untuk(str(pemain.get_meta("jantina", "lelaki")), gaya_teks)
		rect_kepala = R_KEPALA_VARIASI
	elif kepala_var != 0:
		tex_kepala = KEPALA_VARIASI[kepala_var] as Texture2D
		rect_kepala = R_KEPALA_VARIASI
	_pasang("CutKepala", tex_kepala, rect_kepala, spr_sumber, angkasa, keluarga, "kepala", bingkai, true)
	var rambut := _spr.get("CutRambut") as Sprite2D
	if rambut != null:
		if ada_profil_rambut:
			var lapisan_r: Dictionary = ProfilPemainRef.lapisan_gaya(gaya_lapisan)
			rambut.visible = true
			rambut.texture = lapisan_r.get("rambut") as Texture2D
			rambut.centered = true
			rambut.position = Vector2.ZERO
			rambut.rotation = 0.0
			rambut.scale = Vector2.ONE
			rambut.offset = Vector2.ZERO
			rambut.flip_h = false
			rambut.flip_v = false
		else:
			rambut.visible = false
			if rambut.material != null:
				rambut.material = null
	_kemas_material_kepala(pemain, ada_head, ada_profil_lama, ada_lapisan)

## Warna kulit/rambut profil melalui shader (geometri PNG tidak diubah).
func _kemas_material_kepala(pemain: Node, ada_head: bool, ada_profil_lama: bool,
		ada_lapisan: bool) -> void:
	var sp: Sprite2D = _spr.get("CutKepala") as Sprite2D
	if sp == null:
		return
	var rambut: Sprite2D = _spr.get("CutRambut") as Sprite2D
	if ada_head or (not ada_profil_lama and not ada_lapisan):
		if sp.material != null:
			sp.material = null
		if rambut != null and rambut.material != null:
			rambut.material = null
		return
	var jantina: String = str(pemain.get_meta("jantina", "lelaki"))
	var rambut_lalai: int = ProfilPemainRef.warna_rambut_lalai(jantina)
	var warna_kulit: Color = ProfilPemainRef.warna_kulit_ke(int(pemain.get_meta("warna_kulit", 0)))
	var warna_rambut: Color = ProfilPemainRef.warna_rambut_ke(int(pemain.get_meta("warna_rambut", rambut_lalai)))
	if ada_lapisan:
		var mat_kulit: ShaderMaterial = sp.material as ShaderMaterial
		if mat_kulit == null or mat_kulit.shader != SHADER_WARNA_KEPALA:
			mat_kulit = ShaderMaterial.new()
			mat_kulit.shader = SHADER_WARNA_KEPALA
			sp.material = mat_kulit
		mat_kulit.set_shader_parameter("mod_lapisan", 1)
		mat_kulit.set_shader_parameter("warna_kulit", warna_kulit)
		mat_kulit.set_shader_parameter("warna_rambut", warna_rambut)
		if rambut != null:
			var mat_rambut: ShaderMaterial = rambut.material as ShaderMaterial
			if mat_rambut == null or mat_rambut.shader != SHADER_WARNA_KEPALA:
				mat_rambut = ShaderMaterial.new()
				mat_rambut.shader = SHADER_WARNA_KEPALA
				rambut.material = mat_rambut
			mat_rambut.set_shader_parameter("mod_lapisan", 2)
			mat_rambut.set_shader_parameter("warna_kulit", warna_kulit)
			mat_rambut.set_shader_parameter("warna_rambut", warna_rambut)
		return
	# Profil lama satu gambar: shader auto-kesan kawasan warna asal.
	var mat: ShaderMaterial = sp.material as ShaderMaterial
	if mat == null or mat.shader != SHADER_WARNA_KEPALA:
		mat = ShaderMaterial.new()
		mat.shader = SHADER_WARNA_KEPALA
		sp.material = mat
	mat.set_shader_parameter("mod_lapisan", 0)
	mat.set_shader_parameter("warna_kulit", warna_kulit)
	mat.set_shader_parameter("warna_rambut", warna_rambut)
	if rambut != null and rambut.material != null:
		rambut.material = null

## Kepala variasi sah daripada meta (81..90); 0 bermakna guna lalai 87.
func _kepala_sah(nilai) -> int:
	var n: int = int(nilai)
	if n >= 81 and n <= 90 and KEPALA_VARIASI.has(n):
		return n
	return 0

func _ada_kaki(keluarga: String) -> bool:
	var geo: Dictionary = DefRef.geometri_bahagian(keluarga, "kaki")
	if geo.is_empty():
		return true
	return float(geo.get("w", 0.0)) > 0.0 and float(geo.get("h", 0.0)) > 0.0

func _animasi(keluarga: String, bahagian: String, bingkai: int) -> Dictionary:
	var hasil: Dictionary = {"visible": true, "sudut": 0.0, "offset": Vector2.ZERO}
	var fam = DefRef.ANIMASI_BAHAGIAN.get(keluarga, {})
	if typeof(fam) != TYPE_DICTIONARY:
		return hasil
	var a = (fam as Dictionary).get(bahagian, {})
	if typeof(a) != TYPE_DICTIONARY:
		return hasil
	var kamus: Dictionary = a as Dictionary
	var lihat = kamus.get("visible", [])
	if typeof(lihat) == TYPE_ARRAY and not (lihat as Array).is_empty():
		var idx_l: int = clampi(bingkai, 0, (lihat as Array).size() - 1)
		hasil["visible"] = int((lihat as Array)[idx_l]) != 0
	var sudut_data = kamus.get("sudut", [])
	if typeof(sudut_data) == TYPE_ARRAY and not (sudut_data as Array).is_empty():
		var idx_s: int = clampi(bingkai, 0, (sudut_data as Array).size() - 1)
		hasil["sudut"] = float((sudut_data as Array)[idx_s])
	var offset_data = kamus.get("offset", [])
	if typeof(offset_data) == TYPE_ARRAY and not (offset_data as Array).is_empty():
		var idx_o: int = clampi(bingkai, 0, (offset_data as Array).size() - 1)
		hasil["offset"] = offset_data[idx_o]
	return hasil

func _pusat_kanvas(rect: Rect2, sumber: Sprite2D, angkasa: bool) -> Vector2:
	var c: Vector2 = rect.position + rect.size * 0.5
	if angkasa:
		return Vector2(
			AX - ANGKASA_W * 0.5 + sumber.offset.x + c.x * SX,
			AY - ANGKASA_H * 0.5 + sumber.offset.y + c.y * SY)
	return Vector2(
		BASE_W - AX - BASE_W * 0.5 + sumber.offset.x - c.x * SX,
		ANGKASA_H - AY - BASE_ANJAK - BASE_H * 0.5 + sumber.offset.y - c.y * SY)

func _pasang(nama: String, tex: Texture2D, rect: Rect2, sumber: Sprite2D,
		angkasa: bool, keluarga: String, bahagian: String, bingkai: int,
		aktif: bool, tambah_sudut: float = 0.0) -> void:
	var sp: Sprite2D = _spr.get(nama) as Sprite2D
	if sp == null:
		return
	if not aktif:
		sp.visible = false
		return
	var anim: Dictionary = _animasi(keluarga, bahagian, bingkai)
	if not bool(anim.get("visible", true)):
		sp.visible = false
		return
	sp.visible = true
	sp.texture = tex
	sp.centered = true
	sp.offset = Vector2.ZERO
	sp.flip_h = false
	sp.flip_v = false
	# Saiz penuh kanvas (rect = saiz tekstur) guna SX/SY tepat; tekstur lain
	# (kepala variasi) dinaikkan ikut nisbah aspek supaya muat dalam rect.
	var skala: Vector2 = Vector2(SX, SY)
	if tex != null and tex.get_size() != rect.size:
		var f: float = minf(SX * rect.size.x / maxf(tex.get_width(), 1.0),
			SY * rect.size.y / maxf(tex.get_height(), 1.0))
		skala = Vector2(f, f)
	sp.scale = skala
	var asas_rot: float = 0.0 if angkasa else PI
	sp.rotation = asas_rot + deg_to_rad(float(anim.get("sudut", 0.0)) + tambah_sudut)
	sp.position = _pusat_kanvas(rect, sumber, angkasa) + (anim.get("offset", Vector2.ZERO) as Vector2)

func _kemas_api(sumber: Sprite2D, keadaan: String, keluarga: String, bingkai: int,
		ada_backpack: bool) -> void:
	var sp: Sprite2D = _spr.get("CutApi") as Sprite2D
	if sp == null:
		return
	var terapung: bool = keluarga == "terapung_idle" or keluarga == "terapung_move"
	if not ada_backpack or keadaan != "terapung" or not terapung:
		sp.visible = false
		return
	var kecil: bool = keluarga == "terapung_idle"
	sp.visible = true
	sp.texture = T_API_KECIL if kecil else T_API_BESAR
	sp.centered = true
	sp.offset = Vector2.ZERO
	sp.flip_h = false
	sp.flip_v = false
	var rect: Rect2 = R_API_KECIL if kecil else R_API_BESAR
	var c: Vector2 = rect.position + rect.size * 0.5
	# Pusat bingkai 400x450 berada pada sumber.offset dalam koordinat tempatan.
	var pos: Vector2 = sumber.offset + Vector2(c.x - ANGKASA_W * 0.5, c.y - ANGKASA_H * 0.5)
	var idx: int = clampi(bingkai, 0, 3)
	var skala: Vector2 = (SKALA_API_IDLE as Array)[idx] if kecil else (SKALA_API_MOVE as Array)[idx]
	var pusing: float = float((PUSING_API_IDLE as Array)[idx] if kecil else (PUSING_API_MOVE as Array)[idx])
	sp.scale = skala
	sp.rotation = deg_to_rad(pusing)
	if kecil:
		sp.position = pos
	else:
		sp.position = pos + (ANJAK_API_MOVE as Array)[idx]
