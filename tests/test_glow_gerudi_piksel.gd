extends Node2D

# Ujian piksel glow gerudi Mining Ship (bentuk GARISAN V):
# Render kapal dalam SubViewport, baca piksel dalam kotak sekeliling gerudi.
#   (a) Garisan V kelihatan: baris dekat pangkal lebih lebar daripada baris
#       dekat hujung.
#   (b) Tengah V kosong: tiada piksel glow di dalam V antara dua garisan.
#   (c) Tiada dot/titik terang di hujung; tiada glow di atas titik hujung.
#   (d) Glow di atas sprite kapal.
#   (e) Alat dimatikan: tiada piksel glow.

const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

const SAIZ_VP: int = 120
const PUSAT: Vector2 = Vector2(60.0, 60.0)
const WARNA_LATAR := Color(0.02, 0.05, 0.12)

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _buat_viewport() -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(SAIZ_VP, SAIZ_VP)
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var latar := ColorRect.new()
	latar.color = WARNA_LATAR
	latar.size = Vector2(SAIZ_VP, SAIZ_VP)
	vp.add_child(latar)
	return vp


func _sedia_kapal(vp: SubViewport) -> Node2D:
	var kapal: Node2D = KAPAL_LOMBONG.instantiate()
	vp.add_child(kapal)
	kapal.set_physics_process(false)
	kapal.set_process(false)
	kapal.global_position = PUSAT
	kapal.set("_dipandu", true)
	kapal.set("_alat_aktif", true)
	var lapis = kapal.get("_lapis")
	if lapis != null and is_instance_valid(lapis):
		lapis.visible = false
	return kapal


func _nyala_gerudi(kapal: Node2D, hidup: bool) -> void:
	kapal.set("_alat_aktif", hidup)
	kapal.call("_kemas_kini_senjata", 1.0 / 60.0)
	var gerudi: Node2D = kapal.get("_gerudi")
	gerudi.set_process(false)
	gerudi.set("_masa", PI / 24.0)
	gerudi.set("_alur", 0.0)
	gerudi.position = gerudi.get("_asal")
	gerudi.set("menyentuh", false)
	gerudi.queue_redraw()


func _tunggu_gambar(vp: SubViewport) -> Image:
	for _i in 3:
		await get_tree().process_frame
	RenderingServer.force_draw(false)
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		return Image.new()
	return tex.get_image()


func _beza(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _ialah_glow(a: Color, b: Color) -> bool:
	# Piksel berubah dari tanpa-glow (a) ke dengan-glow (b) dan menjadi sian.
	if _beza(a, b) <= 0.04:
		return false
	return b.g > a.g + 0.02 and b.b > a.b + 0.02 and b.b > b.r + 0.05


## Lebar luar (px) piksel glow pada satu baris: jarak dari piksel glow paling
## kiri ke paling kanan. Alur spiral di tengah tidak mengubah ukuran luar ini.
func _lebar_luar(a: Image, b: Image, y: int) -> int:
	var kiri: int = -1
	var kanan: int = -1
	for x in range(10, SAIZ_VP - 10):
		if _ialah_glow(a.get_pixel(x, y), b.get_pixel(x, y)):
			if kiri < 0:
				kiri = x
			kanan = x
	if kiri < 0:
		return 0
	return kanan - kiri + 1


## Kedudukan glow paling kiri dan paling kanan pada satu baris (x skrin).
func _tepi_glow(a: Image, b: Image, y: int) -> Vector2i:
	var kiri: int = -1
	var kanan: int = -1
	for x in range(10, SAIZ_VP - 10):
		if _ialah_glow(a.get_pixel(x, y), b.get_pixel(x, y)):
			if kiri < 0:
				kiri = x
			kanan = x
	return Vector2i(kiri, kanan)


func _bil_piksel_glow(a: Image, b: Image, y: int) -> int:
	var bil: int = 0
	for x in range(10, SAIZ_VP - 10):
		if _ialah_glow(a.get_pixel(x, y), b.get_pixel(x, y)):
			bil += 1
	return bil


func _jalan() -> void:
	print("MULAI ujian piksel glow V")
	var vp: SubViewport = _buat_viewport()
	var kapal: Node2D = _sedia_kapal(vp)
	await get_tree().process_frame
	var gerudi: Node2D = kapal.get("_gerudi")

	_nyala_gerudi(kapal, true)
	var img_hidup: Image = await _tunggu_gambar(vp)
	_nyala_gerudi(kapal, false)
	var img_mati: Image = await _tunggu_gambar(vp)

	_semak(img_hidup != null and not img_hidup.is_empty(), "p1: Viewport menghasilkan imej piksel")
	if img_hidup == null or img_hidup.is_empty():
		print("LULUS=", lulus)
		get_tree().quit(1)
		return
	_semak(img_mati != null and not img_mati.is_empty(), "p2: imej rujukan tanpa glow wujud")
	_semak(gerudi.get("hidup") == false and (gerudi.call("glow_v") as Dictionary).is_empty(),
		"p2b: alat mati, gerudi tiada glow")

	# Geometri V di skrin (kapal di 60,60; gerudi local (-10)):
	# pangkal lebar di skrin y=54.5 (x=60 +/- 7.5), titik hujung di y=45.0.
	var baris_pangkal: int = 53
	var baris_tengah: int = 50
	var baris_hujung: int = 48
	var baris_titik: int = 45
	var w_pangkal: int = _lebar_luar(img_mati, img_hidup, baris_pangkal)
	var w_tengah: int = _lebar_luar(img_mati, img_hidup, baris_tengah)
	var w_hujung: int = _lebar_luar(img_mati, img_hidup, baris_hujung)
	var w_titik: int = _lebar_luar(img_mati, img_hidup, baris_titik)
	print("UKURAN lebar luar glow (px): pangkal y=%d -> %d, tengah y=%d -> %d, hujung y=%d -> %d, titik y=%d -> %d"
		% [baris_pangkal, w_pangkal, baris_tengah, w_tengah, baris_hujung, w_hujung, baris_titik, w_titik])
	for y in [44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54]:
		print("  baris y=%d lebar_luar=%d piksel_glow=%d"
			% [y, _lebar_luar(img_mati, img_hidup, y), _bil_piksel_glow(img_mati, img_hidup, y)])

	# (a) Bentuk V: lebar di pangkal, menirus ke hujung.
	_semak(w_pangkal >= 12, "p3: garisan V jelas di pangkal (%d px lebar luar)" % w_pangkal)
	_semak(w_pangkal > w_tengah and w_tengah > w_hujung,
		"p4: bentuk V - pangkal (%d) > tengah (%d) > hujung (%d)" % [w_pangkal, w_tengah, w_hujung])
	_semak(w_hujung <= w_pangkal * 0.65,
		"p4b: V menirus ke hujung (%d <= %.1f)" % [w_hujung, w_pangkal * 0.65])

	# (b) Tengah V kosong: piksel di antara dua garisan (bukan alur spiral di
	# tengah gerudi) tidak berubah daripada imej tanpa glow.
	var tengah_kosong: int = 0
	var tengah_sampel: int = 0
	# Baris 54 (dekat pangkal lebar) jauh daripada alur spiral dan halo tepi.
	for dx in [-1, 1]:
		var x: int = int(PUSAT.x) + dx
		var a: Color = img_mati.get_pixel(x, 54)
		var b: Color = img_hidup.get_pixel(x, 54)
		tengah_sampel += 1
		if _beza(a, b) <= 0.02:
			tengah_kosong += 1
	_semak(tengah_sampel > 0 and tengah_kosong == tengah_sampel,
		"p5: tengah V kosong dan telus (%d/%d piksel dalam V tidak berubah)"
		% [tengah_kosong, tengah_sampel])
	# Piksel di luar dua garisan juga tiada glow (baris pangkal, luar V).
	var luar_bersih: bool = true
	for dx in [-12, -11, 11, 12]:
		var x: int = int(PUSAT.x) + dx
		if _beza(img_mati.get_pixel(x, baris_pangkal), img_hidup.get_pixel(x, baris_pangkal)) > 0.02:
			luar_bersih = false
	_semak(luar_bersih, "p5b: tiada piksel glow di luar dua garisan V")

	# (c) Tiada dot/titik terang di hujung; tiada glow di atas titik hujung.
	# Baris y=44 hanya anti-alias 1 px dari hujung garis teras (lebar 2 px);
	# di atasnya tiada glow langsung.
	var di_atas_titik: int = 0
	for y in range(30, baris_titik - 1):
		di_atas_titik += _bil_piksel_glow(img_mati, img_hidup, y)
	_semak(di_atas_titik == 0, "p6: tiada glow di atas titik hujung (y < %d)" % (baris_titik - 1))
	_semak(_bil_piksel_glow(img_mati, img_hidup, baris_titik - 1) <= 2,
		"p6a: baris tepat di atas titik hujung hanya anti-alias nipis (%d px)"
		% _bil_piksel_glow(img_mati, img_hidup, baris_titik - 1))
	var dot_terang: int = 0
	for y in range(40, 50):
		for x in range(40, 80):
			var a: Color = img_mati.get_pixel(x, y)
			var b: Color = img_hidup.get_pixel(x, y)
			if _beza(a, WARNA_LATAR) > 0.08:
				continue
			if _ialah_glow(a, b) and b.r > 0.8 and b.g > 0.85 and b.b > 0.85:
				dot_terang += 1
	_semak(dot_terang == 0, "p6b: tiada piksel dot putih terang di titik hujung")
	_semak(w_titik <= 3 and w_titik < w_hujung,
		"p6c: hujung V tajam, bukan dot (%d px pada baris titik)" % w_titik)

	# (d) Glow di atas sprite: piksel sprite kapal berubah jadi sian.
	var tumpang: int = 0
	var atas_ok: int = 0
	for y in range(44, 55):
		for x in range(40, 80):
			var a: Color = img_mati.get_pixel(x, y)
			var b: Color = img_hidup.get_pixel(x, y)
			if _beza(a, WARNA_LATAR) <= 0.08:
				continue
			tumpang += 1
			if _ialah_glow(a, b) and b.b - b.r > a.b - a.r + 0.03:
				atas_ok += 1
	_semak(tumpang > 0 and atas_ok >= 3,
		"p7: glow menutup piksel sprite kapal pada kawasan bertindih (%d/%d piksel)" % [atas_ok, tumpang])
	var sprite: Node2D = kapal.get("_sprite")
	_semak(int(gerudi.z_index) > int(sprite.z_index),
		"p8: z_index gerudi (%d) lebih tinggi daripada sprite (%d)"
		% [int(gerudi.z_index), int(sprite.z_index)])

	# (e) Alat mati: titik pangkal V ialah latar, tiada piksel glow.
	var titik_pangkal_mati: bool = _beza(img_mati.get_pixel(int(PUSAT.x) - 7, 54), WARNA_LATAR) <= 0.12 \
		and _beza(img_mati.get_pixel(int(PUSAT.x) + 7, 54), WARNA_LATAR) <= 0.12
	_semak(titik_pangkal_mati, "p9: alat mati, tiada piksel glow di kawasan garisan V")

	# (f) Simetri kiri-kanan pada paksi gerudi (x = 60).
	var simetri_ok: bool = true
	for y in [47, 48, 50, 52, 53, 54]:
		var tepi: Vector2i = _tepi_glow(img_mati, img_hidup, y)
		var tengah_garis: float = (float(tepi.x) + float(tepi.y)) * 0.5
		print("  simetri y=%d kiri=%d kanan=%d tengah=%.1f" % [y, tepi.x, tepi.y, tengah_garis])
		if tepi.x < 0 or absf(tengah_garis - PUSAT.x) > 1.0:
			simetri_ok = false
	_semak(simetri_ok, "p10: garisan kiri dan kanan simetri pada paksi gerudi (x=60)")

	# (g) Pangkal V di paras pangkal gerudi (y = 50 + PANGKAL_Y = 54).
	var baris_pangkal_gerudi: int = 50 + int(gerudi.PANGKAL_Y)
	_semak(baris_pangkal_gerudi == 54 and _bil_piksel_glow(img_mati, img_hidup, baris_pangkal_gerudi) > 0,
		"p11: garisan V ada di paras pangkal gerudi (y=%d)" % baris_pangkal_gerudi)
	var glow_bawah: int = 0
	for y in range(baris_pangkal_gerudi + 2, 60):
		glow_bawah += _bil_piksel_glow(img_mati, img_hidup, y)
	_semak(glow_bawah == 0, "p11b: tiada glow di bawah pangkal gerudi")

	# (h) Tiada jurang antara garisan V dengan badan gerudi pada baris pangkal:
	# cari tepi kiri/kanan sprite kapal, kemudian piksel bersebelahan dengannya
	# mesti glow (bukan latar kosong).
	var sprite_kiri: int = -1
	var sprite_kanan: int = -1
	for x in range(40, 80):
		if _beza(img_mati.get_pixel(x, baris_pangkal_gerudi), WARNA_LATAR) > 0.06:
			if sprite_kiri < 0:
				sprite_kiri = x
			sprite_kanan = x
	var jurang_kiri: bool = false
	var jurang_kanan: bool = false
	if sprite_kiri > 0:
		var a_k: Color = img_mati.get_pixel(sprite_kiri - 1, baris_pangkal_gerudi)
		var b_k: Color = img_hidup.get_pixel(sprite_kiri - 1, baris_pangkal_gerudi)
		jurang_kiri = _ialah_glow(a_k, b_k)
	if sprite_kanan > 0 and sprite_kanan < SAIZ_VP - 1:
		var a_n: Color = img_mati.get_pixel(sprite_kanan + 1, baris_pangkal_gerudi)
		var b_n: Color = img_hidup.get_pixel(sprite_kanan + 1, baris_pangkal_gerudi)
		jurang_kanan = _ialah_glow(a_n, b_n)
	_semak(sprite_kiri > 0 and sprite_kanan > sprite_kiri and jurang_kiri and jurang_kanan,
		"p12: tiada jurang antara garisan V dengan badan gerudi (sprite x=%d..%d, kiri=%s kanan=%s)"
		% [sprite_kiri, sprite_kanan, jurang_kiri, jurang_kanan])

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
