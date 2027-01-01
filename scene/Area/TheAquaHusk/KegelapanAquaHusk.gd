extends Node2D

## Kawasan TheAquaHusk: bumbung menutup isi dari luar, gelap bila pemain masuk,
## penutup pandangan menyembunyikan luar kawasan, bulatan cahaya kecil dan kon
## Flashlight dengan line-of-sight. Semua visual hanya untuk pemain tempatan
## (SP & MP) menggunakan skrip kawalan yang sama.

const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const PemainTempatanRef := preload("res://scene/astro/PemainTempatan.gd")
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
const FlashlightVisualRef := preload("res://scene/astro/FlashlightVisual.gd")
const PistolVisualRef := preload("res://scene/astro/PistolVisual.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const ID_GUN: String = "item_0043"
const PENUTUP_SHADER: Shader = preload("res://scene/Area/TheAquaHusk/PenutupLuar.gdshader")
const TOPENG_PETA: Texture2D = preload("res://scene/Area/TheAquaHusk/floor_q80.webp")
const PENUTUP_INSET_PX: float = 3.0
## Cahaya lembut di lantai bawah sekitar mulut tangga (dari lubang tangga di
## bumbung). Hanya spill kecil; kawasan gelap lain kekal gelap.
const POSISI_CAHAYA_TANGGA: Vector2 = Vector2(296.0, 836.0)
const SKALA_CAHAYA_TANGGA: float = 1.4
const ENERGI_CAHAYA_TANGGA: float = 0.5
const WARNA_CAHAYA_TANGGA: Color = Color(1.0, 0.85, 0.62, 1.0)

const ID_FLASHLIGHT: String = "item_0047"
var _sumber_jenis: String = ""
var _pemain_lampu_gun: Node2D = null
var _tangan_lampu_gun: String = ""
## Topeng alpha penutup luar guna WebP penuh 810x1440.
## Nilai lalai ini sama tepat dengan kawasan asal; kawasan sebenar dibaca
## daripada nod Area2D KawasanPenuh/KawasanGelap dalam TheAquaHusk.tscn.
const KAWASAN_LOKAL: Rect2 = Rect2(-128.0, -512.0, 810.0, 1440.0)
## Sempadan gelap: mula tepat di mulut pintu masuk (bawah 756) dan tepi
## kiri/kanan ikut lantai bawah bumbung (kiri -48, kanan 600, atas -330),
## bukan dinding luar. Sempadan ini sama untuk sorok bumbung dan gelap.
const KAWASAN_GELAP_LOKAL: Rect2 = Rect2(-48.0, -330.0, 648.0, 1086.0)

## Node kawasan yang boleh digerak dan diubah saiz terus dalam editor.
@export var nod_kawasan_penuh: NodePath = ^"KawasanPenuh"
@export var nod_kawasan_gelap: NodePath = ^"KawasanGelap"
const JARAK_CAHAYA: float = 300.0
const SUDUT_SEPARUH: float = 0.4537856 # 26 darjah
const BILANGAN_RAY: int = 11
## Kon tidak dikira semula setiap frame: setiap 2 frame fizik atau bila
## pemain bergerak/berpusing melebihi ambang kecil.
const SELANG_FRAME_KON: int = 2
const AMBANG_GERAK_KON: float = 4.0
const AMBANG_PUTAR_KON: float = 0.04
const MASK_SOLID: int = 2 | 8 | 16
const WARNA_GELAP: Color = Color(0.13, 0.16, 0.22, 1.0)
const WARNA_BULATAN: Color = Color(1.0, 0.95, 0.82, 1.0)
const WARNA_KON: Color = WARNA_BULATAN
const WARNA_PENUTUP: Color = Color(0.015, 0.02, 0.035, 1.0)
const ENERGI_CAHAYA: float = 0.7
const SKALA_BULATAN: float = 0.55
const TEKSTUR_CAHAYA_SAIZ: int = 128
const PENUTUP_MARGIN: float = 1600.0
const PENUTUP_LEBIH_SKRIN: float = 512.0

var bumbung: Sprite2D = null
var kanvas_gelap: CanvasModulate = null
var penutup_luar: ColorRect = null
var lampu_bulat: PointLight2D = null
var kon_cahaya: PointLight2D = null
var lampu_tangga: PointLight2D = null
var poly_kon: PackedVector2Array = PackedVector2Array()
var dalam_kawasan_semasa: bool = false
var lampu_menyala: bool = false
var tangan_flashlight: String = ""
var muncung_kon: Vector2 = Vector2.ZERO
var jarak_kon: float = 0.0
var _masa_susut: float = 0.0
var kawasan_lokal: Rect2 = KAWASAN_LOKAL
var kawasan_gelap_lokal: Rect2 = KAWASAN_GELAP_LOKAL
var _cache_kon: Dictionary = {}
var _cache_bingkai: int = -1
var bilangan_kira_kon: int = 0
var _bingkai_kon: int = -1
var _pos_kon: Vector2 = Vector2.ZERO
var _arah_kon: Vector2 = Vector2.ZERO
var _muncung_dikira: Vector2 = Vector2.ZERO
var _kunci_kon: String = ""
var _visual_sedia: bool = false


func _ready() -> void:
	add_to_group("KegelapanAquaHusk")
	bumbung = get_node_or_null("Bumbung") as Sprite2D
	_kemas_kawasan()
	_sediakan_visual()
	_visual_sedia = true


## Baca kawasan penuh dan kawasan gelap daripada nod Area2D dalam scene.
## Jika nod tiada atau bentuk tidak sah, guna nilai lalai asal supaya tingkah
## laku lama kekal. Dipanggil sekali semasa _ready; editor/ujian boleh panggil
## terus bila nod kawasan diubah.
func _kemas_kawasan() -> void:
	_cache_kon.clear()
	_cache_bingkai = -1
	var penuh := _rect_dari_area(get_node_or_null(nod_kawasan_penuh))
	if penuh.size.x > 0.0 and penuh.size.y > 0.0:
		kawasan_lokal = penuh
	else:
		kawasan_lokal = KAWASAN_LOKAL
	var gelap := _rect_dari_area(get_node_or_null(nod_kawasan_gelap))
	if gelap.size.x > 0.0 and gelap.size.y > 0.0:
		kawasan_gelap_lokal = gelap
	else:
		kawasan_gelap_lokal = KAWASAN_GELAP_LOKAL


## Rect2 dalam ruang lokal TheAquaHusk daripada Area2D + CollisionShape2D
## berbentuk RectangleShape2D. Kedudukan/saiz/putaran nod dihormati.
func _rect_dari_area(area: Node) -> Rect2:
	if area == null or not (area is Area2D) or not area.is_inside_tree():
		return Rect2()
	var bentuk: CollisionShape2D = null
	for anak in area.get_children():
		if anak is CollisionShape2D:
			bentuk = anak as CollisionShape2D
			break
	if bentuk == null or not (bentuk.shape is RectangleShape2D):
		return Rect2()
	var segi := bentuk.shape as RectangleShape2D
	if segi.size.x <= 0.0 or segi.size.y <= 0.0:
		return Rect2()
	var xf: Transform2D = global_transform.affine_inverse() * bentuk.global_transform
	var separuh: Vector2 = segi.size * 0.5
	var kiri_atas := Vector2(INF, INF)
	var kanan_bawah := Vector2(-INF, -INF)
	for titik in [Vector2(-separuh.x, -separuh.y), Vector2(separuh.x, -separuh.y),
			separuh, Vector2(-separuh.x, separuh.y)]:
		var lokal: Vector2 = xf * titik
		kiri_atas.x = minf(kiri_atas.x, lokal.x)
		kiri_atas.y = minf(kiri_atas.y, lokal.y)
		kanan_bawah.x = maxf(kanan_bawah.x, lokal.x)
		kanan_bawah.y = maxf(kanan_bawah.y, lokal.y)
	return Rect2(kiri_atas, kanan_bawah - kiri_atas)


func _sediakan_visual() -> void:
	if _visual_sedia and kanvas_gelap != null and is_instance_valid(kanvas_gelap) \
			and lampu_bulat != null and is_instance_valid(lampu_bulat) \
			and kon_cahaya != null and is_instance_valid(kon_cahaya) \
			and lampu_tangga != null and is_instance_valid(lampu_tangga) \
			and penutup_luar != null and is_instance_valid(penutup_luar):
		return
	if kanvas_gelap == null:
		kanvas_gelap = CanvasModulate.new()
		kanvas_gelap.name = "KanvasGelap"
		kanvas_gelap.color = WARNA_GELAP
		kanvas_gelap.visible = false
		add_child(kanvas_gelap)
	if lampu_bulat == null:
		lampu_bulat = PointLight2D.new()
		lampu_bulat.name = "BulatanCahaya"
		lampu_bulat.texture = _tekstur_bulatan()
		lampu_bulat.color = WARNA_BULATAN
		lampu_bulat.energy = ENERGI_CAHAYA
		lampu_bulat.texture_scale = SKALA_BULATAN
		lampu_bulat.z_index = 70
		lampu_bulat.visible = false
		add_child(lampu_bulat)
	if lampu_tangga == null:
		lampu_tangga = PointLight2D.new()
		lampu_tangga.name = "CahayaTangga"
		lampu_tangga.texture = _tekstur_bulatan()
		lampu_tangga.color = WARNA_CAHAYA_TANGGA
		lampu_tangga.energy = ENERGI_CAHAYA_TANGGA
		lampu_tangga.texture_scale = SKALA_CAHAYA_TANGGA
		lampu_tangga.position = POSISI_CAHAYA_TANGGA
		lampu_tangga.z_index = 69
		lampu_tangga.visible = false
		add_child(lampu_tangga)
	if kon_cahaya == null:
		kon_cahaya = PointLight2D.new()
		kon_cahaya.name = "KonFlashlight"
		kon_cahaya.texture = _tekstur_kon()
		kon_cahaya.color = WARNA_KON
		kon_cahaya.energy = ENERGI_CAHAYA
		kon_cahaya.texture_scale = 2.0 * JARAK_CAHAYA / float(TEKSTUR_CAHAYA_SAIZ)
		# Tiada occluder/bayang tajam; kon dipendekkan berfade ikut raycast.
		kon_cahaya.shadow_enabled = false
		kon_cahaya.z_index = 71
		kon_cahaya.visible = false
		add_child(kon_cahaya)
	if penutup_luar == null:
		penutup_luar = ColorRect.new()
		penutup_luar.name = "PenutupLuar"
		penutup_luar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		penutup_luar.position = kawasan_lokal.position - Vector2(PENUTUP_MARGIN, PENUTUP_MARGIN)
		penutup_luar.size = kawasan_lokal.size + Vector2(PENUTUP_MARGIN * 2.0, PENUTUP_MARGIN * 2.0)
		penutup_luar.color = Color.WHITE
		penutup_luar.z_index = 200
		var isi_peta := get_node_or_null("Sprite2D") as Sprite2D
		var topeng_peta: Texture2D = isi_peta.texture \
			if isi_peta != null and isi_peta.texture != null else TOPENG_PETA
		var bahan_penutup := ShaderMaterial.new()
		bahan_penutup.shader = PENUTUP_SHADER
		bahan_penutup.set_shader_parameter("topeng", topeng_peta)
		bahan_penutup.set_shader_parameter("warna_luar", WARNA_PENUTUP)
		bahan_penutup.set_shader_parameter("asal_tutup", penutup_luar.position)
		bahan_penutup.set_shader_parameter("ukuran_tutup", penutup_luar.size)
		bahan_penutup.set_shader_parameter("kawasan_lokal", Vector4(
			kawasan_lokal.position.x, kawasan_lokal.position.y,
			kawasan_lokal.size.x, kawasan_lokal.size.y))
		bahan_penutup.set_shader_parameter("saiz_topeng", topeng_peta.get_size())
		bahan_penutup.set_shader_parameter("inset_px", PENUTUP_INSET_PX)
		penutup_luar.material = bahan_penutup
		penutup_luar.visible = false
		add_child(penutup_luar)


func _gradien_cahaya() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 0.95, 1.0),
		Color(1.0, 0.95, 0.8, 0.55),
		Color(1.0, 0.9, 0.7, 0.0),
	])
	return g


func _tekstur_bulatan() -> GradientTexture2D:
	var g := _gradien_cahaya()
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = TEKSTUR_CAHAYA_SAIZ
	tex.height = TEKSTUR_CAHAYA_SAIZ
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


## Tekstur PointLight2D untuk kon Flashlight: puncak di tengah tekstur,
## memanjang ke kanan (diputar ikut arah hadap), gradien radial sama seperti
## bulatan dan tepi sudut lembut dalam lingkungan 52 darjah.
func _tekstur_kon() -> ImageTexture:
	var saiz: int = TEKSTUR_CAHAYA_SAIZ
	var g := _gradien_cahaya()
	var img := Image.create(saiz, saiz, false, Image.FORMAT_RGBA8)
	var separuh: float = float(saiz) * 0.5
	for y in saiz:
		for x in saiz:
			var px: float = (float(x) + 0.5 - separuh) / separuh
			var py: float = (float(y) + 0.5 - separuh) / separuh
			var r: float = sqrt(px * px + py * py)
			var c: Color = Color(1.0, 1.0, 0.95, 0.0)
			if r <= 1.0:
				var warna: Color = g.sample(clampf(r, 0.0, 1.0))
				var topeng_sudut: float = 0.0
				if px > 0.0:
					var sudut: float = absf(atan2(py, px))
					if sudut < SUDUT_SEPARUH:
						topeng_sudut = 1.0 - smoothstep(SUDUT_SEPARUH * 0.55, SUDUT_SEPARUH, sudut)
				# Teras lembut di puncak: tiada potongan/wak cantik tajam dekat muncung.
				var teras: float = 1.0 - smoothstep(0.015, 0.055, r)
				c = Color(warna.r, warna.g, warna.b, warna.a * maxf(topeng_sudut, teras))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _pemain_tempatan() -> Node2D:
	if not is_inside_tree():
		return null
	if NetworkManager.aktif and bool(NetworkManager.mod_server):
		return null
	var p: Node = PemainTempatanRef.cari(get_tree())
	if p != null and p is Node2D and is_instance_valid(p):
		return p as Node2D
	return null


func dalam_kawasan(pos_dunia: Vector2) -> bool:
	return kawasan_gelap_lokal.has_point(to_local(pos_dunia))


## Benar bila pemain berada dalam lapisan gelap TheAquaHusk (ID 1).
## Pemain tanpa medan ID (ujian lama) guna posisi dalam rect KawasanGelap.
func _dalam_gelap_pemain(pemain: Node) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	if "id_lapisan_kawasan" in pemain:
		return int(pemain.get("id_lapisan_kawasan")) == LapisanRef.ID_AQUA
	if pemain is Node2D:
		return dalam_kawasan((pemain as Node2D).global_position)
	return false


## Benar bila posisi dunia berada di atas kawasan bumbung TheAquaHusk.
func di_atas_bumbung(pos_dunia: Vector2) -> bool:
	return kawasan_lokal.has_point(to_local(pos_dunia))


## Benar bila titik dunia `pos_dunia` perlu dinilai dengan peraturan gelap
## untuk pemain tempatan: dalam rect KawasanGelap ATAU pemain tempatan berada
## dalam lapisan gelap TheAquaHusk (ID 1). Lantai bawah (termasuk koridor
## bawah di luar rect KawasanGelap) turut gelap bila ID 1.
func _gelap_untuk_titik(pos_dunia: Vector2) -> bool:
	if dalam_kawasan(pos_dunia):
		return true
	var pemain := _pemain_tempatan()
	return pemain != null and _dalam_gelap_pemain(pemain)


## Benar bila titik dunia `pos_dunia` sedang disuluh kon Flashlight pemain
## tempatan dalam kawasan gelap. Dipakai konsol/objek lain untuk bertukar
## dari gelap+kabur kepada terang+tajam tanpa logik cahaya berasingan.
func disuluh_flashlight(pos_dunia: Vector2) -> bool:
	if not _gelap_untuk_titik(pos_dunia):
		return false
	if not lampu_menyala or _sumber_jenis == "":
		return false
	if poly_kon.size() < 3 or jarak_kon <= 0.0:
		return false
	return Geometry2D.is_point_in_polygon(to_local(pos_dunia), poly_kon)


## Jejari sebenar bulatan cahaya kecil `lampu_bulat` dalam piksel dunia:
## separuh saiz tekstur radial (128 / 2) x SKALA_BULATAN 0.55 = 35.2 px.
func jejari_bulatan() -> float:
	return float(TEKSTUR_CAHAYA_SAIZ) * 0.5 * SKALA_BULATAN


## Benar bila titik dunia `pos_dunia` berada dalam bulatan cahaya kecil
## (`lampu_bulat`) yang mengelilingi pemain. Bulatan hanya aktif bila lampu
## menyala (Flashlight atau lampu Gun berfungsi); lampu habis/tiada tak dikira.
func disuluh_bulatan(pos_dunia: Vector2) -> bool:
	if not _gelap_untuk_titik(pos_dunia):
		return false
	if not lampu_menyala or _sumber_jenis == "":
		return false
	if lampu_bulat == null or not is_instance_valid(lampu_bulat) or not lampu_bulat.visible:
		return false
	var pemain := _pemain_tempatan()
	if pemain == null:
		return false
	return pemain.global_position.distance_to(pos_dunia) <= jejari_bulatan()


## Cahaya untuk Broken Wall Console: kon Flashlight/lampu Gun ATAU bulatan
## cahaya kecil keliling pemain.
func disuluh_konsol(pos_dunia: Vector2) -> bool:
	return disuluh_flashlight(pos_dunia) or disuluh_bulatan(pos_dunia)


## Poligon kon untuk satu sumber ("flashlight" atau "gun") pada bingkai ini.
## Poly utama (_kira_kon) digunakan bila sumber itu sama dengan sumber visual.
func _poly_untuk_sumber(pemain: Node, jenis: String, tangan: String,
		arah: Vector2, sasaran: Node = null) -> PackedVector2Array:
	if jenis == _sumber_jenis and lampu_menyala and sasaran == null:
		var tangan_utama: String = tangan_flashlight if jenis == "flashlight" else _tangan_lampu_gun
		if tangan == tangan_utama and poly_kon.size() >= 3:
			return poly_kon
	var bingkai: int = Engine.get_physics_frames()
	if bingkai != _cache_bingkai:
		_cache_bingkai = bingkai
		_cache_kon.clear()
	var id_sasaran: int = 0
	if sasaran != null and is_instance_valid(sasaran):
		id_sasaran = sasaran.get_instance_id()
	var kunci: String = "%s|%s|%.3f|%.3f|%.2f|%.2f|%d" % [
		jenis, tangan, arah.x, arah.y,
		(float(pemain.global_position.x) if pemain is Node2D else 0.0),
		(float(pemain.global_position.y) if pemain is Node2D else 0.0), id_sasaran]
	if _cache_kon.has(kunci):
		return _cache_kon[kunci] as PackedVector2Array
	var asal: Vector2 = PistolVisualRef.muncung_dunia(pemain, tangan) if jenis == "gun" \
		else FlashlightVisualRef.muncung_dunia(pemain, tangan)
	var ruang: PhysicsDirectSpaceState2D = null
	if is_inside_tree() and get_world_2d() != null:
		ruang = get_world_2d().direct_space_state
	var dunia_poly: PackedVector2Array = SuluhanRef.poly_kon_ruang(ruang, asal, arah, sasaran)
	var lokal := PackedVector2Array()
	for p in dunia_poly:
		lokal.append(to_local(p))
	_cache_kon[kunci] = lokal
	return lokal


## Suluhan sah untuk tembakan: Flashlight yang berfungsi menyuluh semua senjata;
## lampu Gun hanya untuk tembakan dari Gun yang sama (tangan_gun mesti sepadan).
## Jika kedua-dua ada, sasaran boleh berada dalam mana-mana kon yang sah.
func disuluh_untuk_tembakan(pos_dunia: Vector2, tangan_gun: String = "",
		sasaran: Node = null) -> bool:
	if not _gelap_untuk_titik(pos_dunia):
		return false
	var pemain := _pemain_tempatan()
	if pemain == null:
		return false
	var titik_lokal: Vector2 = to_local(pos_dunia)
	var arah: Vector2 = GunAutoFireRef.arah_hadap(pemain)
	# 1) Flashlight (mana-mana Gun).
	var fl_sah: bool = false
	var t_fl: String = _tangan_pegang(pemain)
	if t_fl != "" and _durability_ok(pemain, t_fl):
		fl_sah = true
		var poly_fl := _poly_untuk_sumber(pemain, "flashlight", t_fl, arah, sasaran)
		if poly_fl.size() >= 3 and Geometry2D.is_point_in_polygon(titik_lokal, poly_fl):
			return true
	# 2) Lampu Gun yang sedang menembak (tangan mesti sepadan).
	var gun_sah: bool = false
	if tangan_gun == "left_hand" or tangan_gun == "right_hand":
		if _gun_lampu_ok(pemain, tangan_gun):
			gun_sah = true
			var poly_gun := _poly_untuk_sumber(pemain, "gun", tangan_gun, arah, sasaran)
			if poly_gun.size() >= 3 and Geometry2D.is_point_in_polygon(titik_lokal, poly_gun):
				return true
	if not fl_sah and not gun_sah:
		return false
	# Sasaran terlalu dekat: pusatnya boleh berada di luar kon sempit kerana
	# muncung Flashlight/Gun berofset dari pusat pemain. Guna kon dari pusat
	# pemain (arah dan line-of-sight yang sama) supaya jarak dekat tidak kaku.
	if pos_dunia.distance_to(pemain.global_position) <= SuluhanRef.JARAK_KON_DEKAT:
		var ruang: PhysicsDirectSpaceState2D = null
		if is_inside_tree() and get_world_2d() != null:
			ruang = get_world_2d().direct_space_state
		var poly_dekat: PackedVector2Array = SuluhanRef.poly_kon_ruang(
			ruang, pemain.global_position, arah, sasaran)
		if poly_dekat.size() >= 3 and Geometry2D.is_point_in_polygon(pos_dunia, poly_dekat):
			return true
	return false


func _process(delta: float) -> void:
	_kemas_kini(delta)


## Kemas kini bumbung, kegelapan, penutup luar, cahaya dan durability. Boleh
## dipanggil terus oleh ujian headless dengan delta tertentu.
func _kemas_kini(delta: float = 0.0) -> void:
	if not _visual_sedia:
		_sediakan_visual()
		_visual_sedia = true
	# Semua entiti dinamik (pemain, proksi MP, peluru, dron, loot, kesan) ikut
	# peraturan z lapisan yang sama, tidak kira pemain tempatan ada atau tidak.
	_kemas_z_lapisan_dinamik()
	var pemain := _pemain_tempatan()
	if pemain == null:
		_tidak_aktif()
		return
	var pos: Vector2 = pemain.global_position
	var dalam: bool = _dalam_gelap_pemain(pemain)
	dalam_kawasan_semasa = dalam
	# Pemain palsu tanpa astro2/group (cth ujian) masih diurus ikut posisi.
	if pemain is CanvasItem and not (pemain as Node).is_in_group(LapisanRef.GRUP_ENTITI_Z):
		var lap_p: int = LapisanRef.id_entiti_dinamik(pemain)
		if "id_lapisan_kawasan" not in pemain and not pemain.has_meta(LapisanRef.META_ID_LAPISAN):
			lap_p = LapisanRef.ID_AQUA if dalam else LapisanRef.ID_LUAR
		LapisanRef.atur_z(pemain as CanvasItem, di_atas_bumbung(pos), lap_p)
		var cut_p := (pemain as Node).get_node_or_null("AuroraVisual/CutoutVisual")
		if cut_p != null and cut_p.has_method("kemas_z_lapisan"):
			cut_p.call("kemas_z_lapisan")
		# Visual cut-out (top_level, z mutlak) ikut z pemain supaya kepala
		# kekal di atas bumbung (z 50) bila pemain ID 0 di atas bumbung.
		var cutout := pemain.get_node_or_null("AuroraVisual/CutoutVisual")
		if cutout != null and cutout.has_method("kemas_z_lapisan"):
			cutout.call("kemas_z_lapisan")
	if bumbung != null and is_instance_valid(bumbung):
		bumbung.visible = not dalam
	if kanvas_gelap != null and is_instance_valid(kanvas_gelap):
		kanvas_gelap.visible = dalam
	if penutup_luar != null and is_instance_valid(penutup_luar):
		penutup_luar.visible = dalam
	if lampu_tangga != null and is_instance_valid(lampu_tangga):
		lampu_tangga.visible = dalam
	if dalam:
		_kemas_penutup()
	if not dalam:
		_mati_lampu()
		return
	var sumber: Dictionary = _sumber_cahaya(pemain)
	var tangan: String = str(sumber.get("tangan", ""))
	var jenis: String = str(sumber.get("jenis", ""))
	if tangan == "" or jenis == "":
		_mati_lampu()
		return
	if jenis == "flashlight" and not _durability_ok(pemain, tangan):
		_mati_lampu()
		return
	if jenis == "flashlight":
		_padam_visual_gun()
		_sumber_jenis = "flashlight"
		tangan_flashlight = tangan
	else:
		tangan_flashlight = ""
		_pemain_lampu_gun = pemain
		_tangan_lampu_gun = tangan
		_sumber_jenis = "gun"
		PistolVisualRef.set_lampu_menyala(pemain, tangan, true)
	lampu_menyala = true
	lampu_bulat.global_position = pos
	lampu_bulat.visible = true
	# delta <= 0.0 bermaksud kemas kini paksa (ujian/panggilan manual).
	_kira_kon(pemain, tangan, delta <= 0.0)
	if jenis == "flashlight":
		_susut_durability(pemain, tangan, delta)
		if not _durability_ok(pemain, tangan):
			_mati_lampu()


## Kemas z semua entiti dinamik berdaftar ikut lapisan kawasan yang sama:
## - ID 0 di dalam footprint bumbung -> z di atas bumbung (z 50): z > 50
##   (pemain 51, cut-out 53, peluru/dron/loot 51, kesan 81).
## - ID 1 (dalam TheAquaHusk) -> kekal z asal (< 50) supaya di bawah bumbung.
## - Di luar footprint -> kekal z asal.
func _kemas_z_lapisan_dinamik() -> void:
	if not is_inside_tree():
		return
	for nod in get_tree().get_nodes_in_group(LapisanRef.GRUP_ENTITI_Z):
		if nod == null or not is_instance_valid(nod) or not (nod is CanvasItem):
			continue
		if (nod as Node).is_queued_for_deletion():
			continue
		var c := nod as CanvasItem
		var pos_e: Vector2 = (c as Node2D).global_position if c is Node2D else Vector2.ZERO
		var dalam_footprint: bool = (c is Node2D) and di_atas_bumbung(pos_e)
		var lap_e: int = LapisanRef.id_entiti_dinamik(c)
		LapisanRef.atur_z(c, dalam_footprint, lap_e)
		# Visual cut-out pemain (top_level, z mutlak) ikut z root pemain.
		var cut := (c as Node).get_node_or_null("AuroraVisual/CutoutVisual")
		if cut != null and cut.has_method("kemas_z_lapisan"):
			cut.call("kemas_z_lapisan")


## Saiz penutup ikut skrin semasa (kamera/zoom/aspek) + margin, jadi luar
## siluet sentiasa ditutup pejal hingga ke tepi skrin tanpa jurang.
func _kemas_penutup() -> void:
	if penutup_luar == null or not is_instance_valid(penutup_luar) or not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var saiz_vp: Vector2 = vp.get_visible_rect().size
	if saiz_vp.x <= 0.0 or saiz_vp.y <= 0.0:
		return
	var songsang: Transform2D = vp.get_canvas_transform().affine_inverse()
	var kiri_atas := Vector2(INF, INF)
	var kanan_bawah := Vector2(-INF, -INF)
	for sudut in [Vector2.ZERO, Vector2(saiz_vp.x, 0.0), saiz_vp, Vector2(0.0, saiz_vp.y)]:
		var lokal: Vector2 = to_local(songsang * sudut)
		kiri_atas.x = minf(kiri_atas.x, lokal.x)
		kiri_atas.y = minf(kiri_atas.y, lokal.y)
		kanan_bawah.x = maxf(kanan_bawah.x, lokal.x)
		kanan_bawah.y = maxf(kanan_bawah.y, lokal.y)
	var lebih := Vector2(PENUTUP_LEBIH_SKRIN, PENUTUP_LEBIH_SKRIN)
	kiri_atas -= lebih
	kanan_bawah += lebih
	var saiz: Vector2 = kanan_bawah - kiri_atas
	if penutup_luar.position.distance_to(kiri_atas) > 0.01:
		penutup_luar.position = kiri_atas
	if penutup_luar.size.distance_to(saiz) > 0.01:
		penutup_luar.size = saiz
	var bahan := penutup_luar.material as ShaderMaterial
	if bahan != null:
		if bahan.get_shader_parameter("asal_tutup") != kiri_atas:
			bahan.set_shader_parameter("asal_tutup", kiri_atas)
		if bahan.get_shader_parameter("ukuran_tutup") != saiz:
			bahan.set_shader_parameter("ukuran_tutup", saiz)
		var kawasan_Shader := Vector4(kawasan_lokal.position.x, kawasan_lokal.position.y,
			kawasan_lokal.size.x, kawasan_lokal.size.y)
		if bahan.get_shader_parameter("kawasan_lokal") != kawasan_Shader:
			bahan.set_shader_parameter("kawasan_lokal", kawasan_Shader)


func _tangan_pegang(pemain: Node) -> String:
	var items: Dictionary = EquipSenjataRef.slot_items(pemain)
	for slot in EquipSenjataRef.SLOTS_TANGAN:
		if str(items.get(slot, "")) == ID_FLASHLIGHT:
			return str(slot)
	return ""

func _gun_lampu_ok(pemain: Node, slot: String) -> bool:
	if slot != "left_hand" and slot != "right_hand":
		return false
	var items: Dictionary = EquipSenjataRef.slot_items(pemain)
	if str(items.get(slot, "")) != ID_GUN:
		return false
	var d: Dictionary = DurabilityRef.data_alat(pemain, slot)
	return GunUpgradeRef.lamp_terpasang(d) and DurabilityRef.nilai(d) > 0


## Sumber cahaya visual: Flashlight berfungsi dahulu, kemudian Gun berlampu.
func _sumber_cahaya(pemain: Node) -> Dictionary:
	var t_fl: String = _tangan_pegang(pemain)
	if t_fl != "" and _durability_ok(pemain, t_fl):
		return {"jenis": "flashlight", "tangan": t_fl}
	var items: Dictionary = EquipSenjataRef.slot_items(pemain)
	for slot in EquipSenjataRef.SLOTS_TANGAN:
		if _gun_lampu_ok(pemain, str(slot)):
			return {"jenis": "gun", "tangan": str(slot)}
	return {}

func _padam_visual_gun() -> void:
	if _pemain_lampu_gun != null and is_instance_valid(_pemain_lampu_gun) and _tangan_lampu_gun != "":
		PistolVisualRef.set_lampu_menyala(_pemain_lampu_gun, _tangan_lampu_gun, false)
	_pemain_lampu_gun = null
	_tangan_lampu_gun = ""
	_sumber_jenis = ""


func _durability_ok(pemain: Node, tangan: String) -> bool:
	var d: Dictionary = DurabilityRef.data_alat(pemain, tangan)
	if d.is_empty() or str(d.get("id", "")) != ID_FLASHLIGHT:
		return false
	return DurabilityRef.nilai(d) > 0


func _susut_durability(pemain: Node, tangan: String, delta: float) -> void:
	if delta <= 0.0:
		return
	var hasil: Dictionary = DurabilityRef.langkah_masa_flashlight(_masa_susut, delta, true)
	_masa_susut = float(hasil.get("masa", 0.0))
	var n: int = int(hasil.get("susut", 0))
	while n > 0:
		if not _durability_ok(pemain, tangan):
			break
		var ambil: int = mini(n, DurabilityRef.SUSUT_FLASHLIGHT_DIPAKAI)
		DurabilityRef.kurangkan_alat(pemain, tangan, ambil)
		n -= ambil
		if not _durability_ok(pemain, tangan):
			break


func _kira_kon(pemain: Node, tangan: String, paksa: bool = false) -> void:
	var arah: Vector2 = GunAutoFireRef.arah_hadap(pemain)
	var asal: Vector2 = PistolVisualRef.muncung_dunia(pemain, tangan) if _sumber_jenis == "gun" else FlashlightVisualRef.muncung_dunia(pemain, tangan)
	var bingkai: int = Engine.get_physics_frames()
	var kunci: String = "%s|%s" % [_sumber_jenis, tangan]
	var pos: Vector2 = (pemain as Node2D).global_position if pemain is Node2D else Vector2.ZERO
	# Guna semula poligon dan jarak yang sama untuk visual dan semakan.
	if not paksa and poly_kon.size() >= 3 and kunci == _kunci_kon \
			and bingkai - _bingkai_kon >= 0 and bingkai - _bingkai_kon < SELANG_FRAME_KON \
			and pos.distance_to(_pos_kon) <= AMBANG_GERAK_KON \
			and asal.distance_to(_muncung_dikira) <= AMBANG_GERAK_KON \
			and absf(_arah_kon.angle_to(arah)) <= AMBANG_PUTAR_KON:
		return
	_kira_kon_baru(arah, asal, pos, bingkai, kunci)


func _kira_kon_baru(arah: Vector2, asal: Vector2, pos: Vector2, bingkai: int,
		kunci: String) -> void:
	muncung_kon = asal
	var ruang: PhysicsDirectSpaceState2D = null
	if is_inside_tree() and get_world_2d() != null:
		ruang = get_world_2d().direct_space_state
	var dunia_poly: PackedVector2Array = SuluhanRef.poly_kon_ruang(ruang, asal, arah)
	var poly := PackedVector2Array()
	var maks: float = 0.0
	for p in dunia_poly:
		poly.append(to_local(p))
		maks = maxf(maks, asal.distance_to(p))
	poly_kon = poly
	kon_cahaya.global_position = asal
	kon_cahaya.global_rotation = arah.angle()
	# Hujung kon berfade licin; dipendekkan hanya bila seluruh kon terhalang
	# (tiada occluder bayang tajam yang menghasilkan takik).
	var batas: float = clampf(maks, 0.01, JARAK_CAHAYA)
	kon_cahaya.texture_scale = 2.0 * batas / float(TEKSTUR_CAHAYA_SAIZ)
	kon_cahaya.visible = true
	jarak_kon = maks
	_bingkai_kon = bingkai
	_pos_kon = pos
	_arah_kon = arah
	_muncung_dikira = asal
	_kunci_kon = kunci
	bilangan_kira_kon += 1


func _mati_lampu() -> void:
	_padam_visual_gun()
	lampu_menyala = false
	tangan_flashlight = ""
	_masa_susut = 0.0
	jarak_kon = 0.0
	muncung_kon = Vector2.ZERO
	_bingkai_kon = -1
	_kunci_kon = ""
	_pos_kon = Vector2.ZERO
	_arah_kon = Vector2.ZERO
	_muncung_dikira = Vector2.ZERO
	if lampu_bulat != null and is_instance_valid(lampu_bulat):
		lampu_bulat.visible = false
	if kon_cahaya != null and is_instance_valid(kon_cahaya):
		kon_cahaya.visible = false
	poly_kon = PackedVector2Array()


func _tidak_aktif() -> void:
	dalam_kawasan_semasa = false
	if bumbung != null and is_instance_valid(bumbung):
		bumbung.visible = true
	if kanvas_gelap != null and is_instance_valid(kanvas_gelap):
		kanvas_gelap.visible = false
	if penutup_luar != null and is_instance_valid(penutup_luar):
		penutup_luar.visible = false
	if lampu_tangga != null and is_instance_valid(lampu_tangga):
		lampu_tangga.visible = false
	_mati_lampu()
