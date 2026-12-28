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
const PENUTUP_SHADER: Shader = preload("res://scene/Area/TheAquaHusk/PenutupLuar.gdshader")
const TOPENG_PETA: Texture2D = preload("res://scene/Area/TheAquaHusk/Image_140.png")
const PENUTUP_INSET_PX: float = 3.0

const ID_FLASHLIGHT: String = "item_0047"
## Topeng alpha penutup luar guna PNG penuh 810x1440.
const KAWASAN_LOKAL: Rect2 = Rect2(-128.0, -512.0, 810.0, 1440.0)
## Sempadan gelap: sisi kiri/kanan/atas sama, tepi bawah masuk 120 px ke dalam.
const KEDALAMAN_GELAP_BAWAH: float = 120.0
const KAWASAN_GELAP_LOKAL: Rect2 = Rect2(-128.0, -512.0, 810.0, 1320.0)
const JARAK_CAHAYA: float = 300.0
const SUDUT_SEPARUH: float = 0.4537856 # 26 darjah
const BILANGAN_RAY: int = 21
const MASK_SOLID: int = 2 | 8 | 16
const WARNA_GELAP: Color = Color(0.13, 0.16, 0.22, 1.0)
const WARNA_BULATAN: Color = Color(1.0, 0.95, 0.82, 1.0)
const WARNA_KON: Color = WARNA_BULATAN
const WARNA_PENUTUP: Color = Color(0.015, 0.02, 0.035, 1.0)
const ENERGI_CAHAYA: float = 0.7
const SKALA_BULATAN: float = 0.55
const TEKSTUR_CAHAYA_SAIZ: int = 128
## Kon guna PointLight2D yang sama seperti bulatan; occluder bayang mengikut
## light_mask lalai (1) supaya item lalai menerima bayang dan dinding/perabot
## menghalang cahaya. Tiada cahaya berbayang lain dalam projek ini.
const MASK_OCLUDER_KON: int = 1
const TEBAL_OCLUDER_KON: float = 8.0
const LANJUT_OCLUDER_KON: float = 2.0
const PENUTUP_MARGIN: float = 1600.0
const PENUTUP_LEBIH_SKRIN: float = 512.0

var bumbung: Sprite2D = null
var kanvas_gelap: CanvasModulate = null
var penutup_luar: ColorRect = null
var lampu_bulat: PointLight2D = null
var kon_cahaya: PointLight2D = null
var poly_kon: PackedVector2Array = PackedVector2Array()
var _occluder_kon: Array[LightOccluder2D] = []
var dalam_kawasan_semasa: bool = false
var lampu_menyala: bool = false
var tangan_flashlight: String = ""
var muncung_kon: Vector2 = Vector2.ZERO
var jarak_kon: float = 0.0
var _masa_susut: float = 0.0


func _ready() -> void:
	bumbung = get_node_or_null("Bumbung") as Sprite2D
	_sediakan_visual()


func _sediakan_visual() -> void:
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
	if kon_cahaya == null:
		kon_cahaya = PointLight2D.new()
		kon_cahaya.name = "KonFlashlight"
		kon_cahaya.texture = _tekstur_kon()
		kon_cahaya.color = WARNA_KON
		kon_cahaya.energy = ENERGI_CAHAYA
		kon_cahaya.texture_scale = 2.0 * JARAK_CAHAYA / float(TEKSTUR_CAHAYA_SAIZ)
		kon_cahaya.shadow_enabled = true
		kon_cahaya.shadow_color = Color(0.0, 0.0, 0.0, 1.0)
		kon_cahaya.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		kon_cahaya.shadow_filter_smooth = 1.0
		kon_cahaya.shadow_item_cull_mask = MASK_OCLUDER_KON
		kon_cahaya.z_index = 71
		kon_cahaya.visible = false
		add_child(kon_cahaya)
	if _occluder_kon.is_empty():
		_sediakan_occluder_kon()
	if penutup_luar == null:
		penutup_luar = ColorRect.new()
		penutup_luar.name = "PenutupLuar"
		penutup_luar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		penutup_luar.position = KAWASAN_LOKAL.position - Vector2(PENUTUP_MARGIN, PENUTUP_MARGIN)
		penutup_luar.size = KAWASAN_LOKAL.size + Vector2(PENUTUP_MARGIN * 2.0, PENUTUP_MARGIN * 2.0)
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
			KAWASAN_LOKAL.position.x, KAWASAN_LOKAL.position.y,
			KAWASAN_LOKAL.size.x, KAWASAN_LOKAL.size.y))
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
			if r <= 0.03:
				# Teras kecil di puncak supaya api kon terang tepat di muncung.
				var teras: Color = g.sample(clampf(r, 0.0, 1.0))
				c = Color(teras.r, teras.g, teras.b, teras.a)
			elif px > 0.0 and r <= 1.0:
				var sudut: float = absf(atan2(py, px))
				if sudut < SUDUT_SEPARUH:
					var warna: Color = g.sample(clampf(r, 0.0, 1.0))
					var tepi: float = 1.0 - smoothstep(SUDUT_SEPARUH * 0.72, SUDUT_SEPARUH, sudut)
					c = Color(warna.r, warna.g, warna.b, warna.a * tepi)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _sediakan_occluder_kon() -> void:
	for i in BILANGAN_RAY + 1:
		var pol := OccluderPolygon2D.new()
		pol.closed = true
		pol.cull_mode = OccluderPolygon2D.CULL_DISABLED
		var occ := LightOccluder2D.new()
		occ.name = "OccluderKon%d" % i
		occ.occluder = pol
		occ.occluder_light_mask = MASK_OCLUDER_KON
		occ.sdf_collision = false
		occ.visible = false
		add_child(occ)
		_occluder_kon.append(occ)


func _kosongkan_occluder_kon() -> void:
	for occ in _occluder_kon:
		if occ == null or not is_instance_valid(occ):
			continue
		var pol := occ.occluder as OccluderPolygon2D
		if pol != null:
			pol.polygon = PackedVector2Array()
		occ.visible = false


## Bina cincin nipis occluder bayang di sepanjang sempadan poligon LOS
## raycast. Cahaya PointLight2D hanya kekal di dalam poligon itu dan berhenti
## pada dinding/perabot.
func _kemas_occluder_kon(poly: PackedVector2Array) -> void:
	if _occluder_kon.size() < poly.size():
		_kosongkan_occluder_kon()
		return
	var keliling: bool = Geometry2D.is_polygon_clockwise(poly)
	for i in _occluder_kon.size():
		var occ := _occluder_kon[i]
		var pol := occ.occluder as OccluderPolygon2D
		if i >= poly.size() or pol == null:
			if pol != null:
				pol.polygon = PackedVector2Array()
			occ.visible = false
			continue
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		if a.distance_squared_to(b) < 0.0001:
			pol.polygon = PackedVector2Array()
			occ.visible = false
			continue
		var arah_tepi: Vector2 = (b - a).normalized()
		var normal: Vector2 = Vector2(-arah_tepi.y, arah_tepi.x) \
			if keliling else Vector2(arah_tepi.y, -arah_tepi.x)
		var lanjut: Vector2 = arah_tepi * LANJUT_OCLUDER_KON
		var a2: Vector2 = a - lanjut
		var b2: Vector2 = b + lanjut
		pol.polygon = PackedVector2Array([
			a2, b2, b2 + normal * TEBAL_OCLUDER_KON, a2 + normal * TEBAL_OCLUDER_KON,
		])
		occ.visible = true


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
	return KAWASAN_GELAP_LOKAL.has_point(to_local(pos_dunia))


func _process(delta: float) -> void:
	_kemas_kini(delta)


## Kemas kini bumbung, kegelapan, penutup luar, cahaya dan durability. Boleh
## dipanggil terus oleh ujian headless dengan delta tertentu.
func _kemas_kini(delta: float = 0.0) -> void:
	_sediakan_visual()
	var pemain := _pemain_tempatan()
	if pemain == null:
		_tidak_aktif()
		return
	var pos: Vector2 = pemain.global_position
	var dalam: bool = dalam_kawasan(pos)
	dalam_kawasan_semasa = dalam
	if bumbung != null and is_instance_valid(bumbung):
		bumbung.visible = not dalam
	if kanvas_gelap != null and is_instance_valid(kanvas_gelap):
		kanvas_gelap.visible = dalam
	if penutup_luar != null and is_instance_valid(penutup_luar):
		penutup_luar.visible = dalam
	if dalam:
		_kemas_penutup()
	if not dalam:
		_mati_lampu()
		return
	var tangan: String = _tangan_pegang(pemain)
	if tangan == "" or not _durability_ok(pemain, tangan):
		_mati_lampu()
		return
	tangan_flashlight = tangan
	lampu_menyala = true
	lampu_bulat.global_position = pos
	lampu_bulat.visible = true
	_kira_kon(pemain, tangan)
	_susut_durability(pemain, tangan, delta)
	if not _durability_ok(pemain, tangan):
		_mati_lampu()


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


func _tangan_pegang(pemain: Node) -> String:
	var items: Dictionary = EquipSenjataRef.slot_items(pemain)
	for slot in EquipSenjataRef.SLOTS_TANGAN:
		if str(items.get(slot, "")) == ID_FLASHLIGHT:
			return str(slot)
	return ""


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


func _kira_kon(pemain: Node, tangan: String) -> void:
	var arah: Vector2 = GunAutoFireRef.arah_hadap(pemain)
	var asal: Vector2 = FlashlightVisualRef.muncung_dunia(pemain, tangan)
	muncung_kon = asal
	var ruang: PhysicsDirectSpaceState2D = null
	if is_inside_tree() and get_world_2d() != null:
		ruang = get_world_2d().direct_space_state
	var poly := PackedVector2Array()
	poly.append(to_local(asal))
	var maks: float = 0.0
	for i in BILANGAN_RAY:
		var t: float = ((float(i) / float(maxi(BILANGAN_RAY - 1, 1))) - 0.5) * 2.0
		var a: Vector2 = arah.rotated(t * SUDUT_SEPARUH)
		var hujung: Vector2 = asal + a * JARAK_CAHAYA
		var jarak: float = JARAK_CAHAYA
		if ruang != null:
			var q := PhysicsRayQueryParameters2D.create(asal, hujung)
			q.collision_mask = MASK_SOLID
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var kena: Dictionary = ruang.intersect_ray(q)
			if not kena.is_empty():
				var titik: Vector2 = kena.get("position", hujung)
				jarak = clampf(asal.distance_to(titik), 0.0, JARAK_CAHAYA)
		poly.append(to_local(asal + a * jarak))
		maks = maxf(maks, jarak)
	poly_kon = poly
	kon_cahaya.global_position = asal
	kon_cahaya.global_rotation = arah.angle()
	kon_cahaya.visible = true
	jarak_kon = maks
	_kemas_occluder_kon(poly)


func _mati_lampu() -> void:
	lampu_menyala = false
	tangan_flashlight = ""
	_masa_susut = 0.0
	jarak_kon = 0.0
	muncung_kon = Vector2.ZERO
	if lampu_bulat != null and is_instance_valid(lampu_bulat):
		lampu_bulat.visible = false
	if kon_cahaya != null and is_instance_valid(kon_cahaya):
		kon_cahaya.visible = false
	poly_kon = PackedVector2Array()
	_kosongkan_occluder_kon()


func _tidak_aktif() -> void:
	dalam_kawasan_semasa = false
	if bumbung != null and is_instance_valid(bumbung):
		bumbung.visible = true
	if kanvas_gelap != null and is_instance_valid(kanvas_gelap):
		kanvas_gelap.visible = false
	if penutup_luar != null and is_instance_valid(penutup_luar):
		penutup_luar.visible = false
	_mati_lampu()
