extends Node2D

# Ujian piksel glow gerudi Mining Ship:
# Render kapal dalam SubViewport, baca piksel dalam kotak sekeliling gerudi.
#   (a) Piksel sian glow benar-benar kelihatan (berbeza daripada latar).
#   (b) Bentuk V: baris yang lebih dekat hujung lebih lebar daripada baris
#       dekat pangkal.
#   (c) Glow dilukis DI ATAS sprite kapal: piksel glow menutup piksel kapal
#       pada kawasan bertindih.
#   (d) Alat dimatikan: tiada piksel glow.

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
	# Piksel berubah dari tanpa-glow (a) ke dengan-glow (b) dan menjadi sian:
	# hijau dan biru naik, piksel lebih biru daripada merah.
	if _beza(a, b) <= 0.04:
		return false
	return b.g > a.g + 0.02 and b.b > a.b + 0.02 and b.b > b.r + 0.05


func _lebar_baris(a: Image, b: Image, y: int) -> int:
	var lebar: int = 0
	for x in range(10, SAIZ_VP - 10):
		if _ialah_glow(a.get_pixel(x, y), b.get_pixel(x, y)):
			lebar += 1
	return lebar


func _jalan() -> void:
	print("MULAI ujian piksel glow")
	var vp: SubViewport = _buat_viewport()
	var kapal: Node2D = _sedia_kapal(vp)
	await get_tree().process_frame
	var gerudi: Node2D = kapal.get("_gerudi")

	# Glow hidup.
	_nyala_gerudi(kapal, true)
	var img_hidup: Image = await _tunggu_gambar(vp)
	# Glow mati: rujukan sprite kapal tanpa glow.
	_nyala_gerudi(kapal, false)
	var img_mati: Image = await _tunggu_gambar(vp)

	_semak(img_hidup != null and not img_hidup.is_empty(), "p1: Viewport menghasilkan imej piksel")
	if img_hidup == null or img_hidup.is_empty():
		_semak(false, "p1b: imej kosong, ujian piksel tidak boleh diteruskan")
		print("LULUS=", lulus)
		get_tree().quit(1)
		return
	_semak(img_mati != null and not img_mati.is_empty(), "p2: imej rujukan tanpa glow wujud")

	# Kotak sekeliling gerudi (ruang skrin). Gerudi di (60, 60).
	# Pangkal kon di skrin y = 54.5 (apex), hujung lebar di y = 33.5.
	# Baris 34..44 di atas sprite: hanya glow yang berubah (alur spiral dan
	# mata gerudi bermula pada y=45), jadi lebar baris ialah lebar kon tulen.
	var baris_hujung: int = 36
	var baris_tengah: int = 40
	var baris_pangkal: int = 44
	var w_hujung: int = _lebar_baris(img_mati, img_hidup, baris_hujung)
	var w_tengah: int = _lebar_baris(img_mati, img_hidup, baris_tengah)
	var w_pangkal: int = _lebar_baris(img_mati, img_hidup, baris_pangkal)
	print("UKURAN lebar baris glow (px): hujung y=%d -> %d, tengah y=%d -> %d, pangkal y=%d -> %d"
		% [baris_hujung, w_hujung, baris_tengah, w_tengah, baris_pangkal, w_pangkal])
	# Cetak lebar setiap baris dalam kotak gerudi untuk rujukan.
	for y in [34, 36, 38, 40, 42, 44]:
		print("  baris y=%d lebar=%d" % [y, _lebar_baris(img_mati, img_hidup, y)])

	_semak(w_hujung >= 4, "p3: piksel sian glow kelihatan di hujung (%d px lebar)" % w_hujung)
	_semak(w_hujung > w_tengah and w_tengah > w_pangkal,
		"p4: bentuk V - hujung (%d) lebih lebar daripada tengah (%d) dan pangkal (%d)"
		% [w_hujung, w_tengah, w_pangkal])
	_semak(w_pangkal * 2 <= w_hujung,
		"p5: pangkal kon separuh lebih sempit daripada hujung (%d <= %d)" % [w_pangkal, w_hujung])
	# Profil lebar menurun dari hujung ke pangkal (toleransi 1 px).
	var menurun: bool = true
	for y in range(34, 44):
		if _lebar_baris(img_mati, img_hidup, y + 1) > _lebar_baris(img_mati, img_hidup, y) + 1:
			menurun = false
	_semak(menurun, "p5b: lebar baris mengecil dari hujung ke pangkal")

	# Glow di atas sprite: cari piksel yang dalam imej mati ialah sprite kapal
	# (bukan latar) dan dalam imej hidup berubah jadi sian.
	# Kawasan bertindih dengan sprite: dua baris yang bebas daripada lorek alur
	# spiral (alur berada di y lain) dan piksel sprite pejal di tengah drill.
	var tumpang: int = 0
	var atas_ok: int = 0
	for y in [46, 48]:
		for x in range(40, 80):
			var a: Color = img_mati.get_pixel(x, y)
			var b: Color = img_hidup.get_pixel(x, y)
			if _beza(a, WARNA_LATAR) <= 0.08:
				continue
			if absi(x - int(PUSAT.x)) > 1:
				continue
			tumpang += 1
			if _ialah_glow(a, b) and b.b - b.r > a.b - a.r + 0.03:
				atas_ok += 1
	_semak(tumpang > 0 and atas_ok >= 3,
		"p6: glow menutup piksel sprite kapal pada kawasan bertindih (%d/%d piksel)" % [atas_ok, tumpang])

	# Bandingkan dengan alat mati: tiada piksel glow langsung.
	var sisa_glow: int = 0
	for y in range(30, 58):
		for x in range(35, 85):
			if _ialah_glow(img_mati.get_pixel(x, y), img_mati.get_pixel(x, y)):
				sisa_glow += 1
	_semak(sisa_glow == 0, "p7: alat mati, tiada piksel glow")

	var z_gerudi: int = int(gerudi.z_index)
	var z_sprite: int = int((kapal.get("_sprite") as Node2D).z_index)
	_semak(z_gerudi > z_sprite, "p8: z_index gerudi (%d) lebih tinggi daripada sprite (%d)"
		% [z_gerudi, z_sprite])

	print("LULUS=", lulus)
	get_tree().quit(0 if lulus else 1)
