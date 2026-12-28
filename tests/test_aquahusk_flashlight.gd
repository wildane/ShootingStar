extends Node2D

## Ujian headless TheAquaHusk gelap + Flashlight (SP: default, MP: -- --mod=mp).
## - Bumbung menutup isi dari luar; disembunyikan hanya untuk pemain tempatan
##   yang masuk ke kawasan. Di dalam gelap: bulatan cerah di keliling pemain.
## - Flashlight resipi Fabricator (1 Steel -> 1 item_0047), nama Flashlight,
##   ikon/sprite pegang, slot Right/Left Hand, durability dan Repair/Scrap.
## - Lampu hanya hidup bila pemain dalam kawasan gelap DAN memegang Flashlight;
##   durability turun hanya semasa lampu menyala; habis 0 -> lampu padam.
## - Kon cahaya berhenti pada dinding/perabot (line-of-sight, mask solid).
## - MP: server authoritatif untuk resipi, craft, equip, durability, repair/scrap.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const FABRICATOR := preload("res://scene/level_3/build_system/fabricator/Fabricator_Actual.tscn")
const FABRICATOR_NEUTRAL_SCRIPT := preload("res://scene/level_3/build_system/neutral/fabricator_neutral.gd")
const SERVER_RESIPI := preload("res://server/server_resipi.gd")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const DurRef := preload("res://scene/Item/Durability.gd")
const FlashVisualRef := preload("res://scene/astro/FlashlightVisual.gd")
const GunAutoRef := preload("res://scene/astro/GunAutoFire.gd")

const ID := "item_0047"
const STEEL := "item_0009"
const IKON := "res://scene/Item/0047Flashlight/flashlight_256.png"
const PEGANG := "res://scene/Item/0047Flashlight/flashlight_pegang_256-1.png"
const SCENE_ITEM := "res://scene/Item/0047Flashlight/0047Flashlight.tscn"
const BUMBUNG := "res://scene/Area/TheAquaHusk/theaquahusk_roof_raster.png"
const TOPENG_PETA := "res://scene/Area/TheAquaHusk/Image_140.png"
const POS_AREA := Vector2(-312.0, -992.0)
const POS_LUAR := Vector2(900.0, 900.0)
const FAIL_SERVER := [
	"user://pemain_inventori.json",
	"user://smelter_base.json",
	"user://smelter_pemain_state.json",
	"user://smelter_plan_state.json",
	"user://kitchen_pemain_state.json",
	"user://kitchen_plan_state.json",
	"user://fabricator_pemain_state.json",
	"user://fabricator_plan_state.json",
	"user://fabricator_neutral.json",
]

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK

var lulus: bool = true
var _mod_mp: bool = false
var _simpan_inv: Array = []
var _sd_inv: Variant = null
var _sandaran: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			_mod_mp = true
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		_simpan_inv = inv.senarai_barang.duplicate(true)
	if FileAccess.file_exists("user://pemain_inventori.json"):
		_sd_inv = FileAccess.get_file_as_bytes("user://pemain_inventori.json")
	_sandaran_fail_server()
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _sandaran_fail_server() -> void:
	for p in FAIL_SERVER:
		if FileAccess.file_exists(p):
			_sandaran[p] = FileAccess.get_file_as_bytes(p)
		else:
			_sandaran[p] = null


func _pulih_fail_server() -> void:
	for p in FAIL_SERVER:
		var data = _sandaran.get(p, null)
		if data == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			continue
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()


func _set_inv(senarai: Array) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	if inv.has_signal("inventory_dikemaskini"):
		inv.emit_signal("inventory_dikemaskini")


func _item(id: String, nama: String, q: int = 1, dura: int = -1) -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon": null, "ikon_path": "",
		"scene_path": "", "kuantiti": q,
	}
	if dura >= 0:
		d["durability"] = dura
	return d


func _srv_item(id: String, nama: String, q: int = 1, dura: int = -1) -> Dictionary:
	var d: Dictionary = {
		"id": id, "nama": nama, "ikon_path": "", "scene_path": "", "kuantiti": q,
	}
	if DurRef.ada(id):
		d["durability"] = maxi(0, dura) if dura >= 0 else 100
	return d


func _jumlah(senarai: Array, id: String) -> int:
	var n: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id:
			n += int(e.get("kuantiti", 0))
	return n


func _ada_dura(senarai: Array, id: String, dura: int) -> bool:
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == id \
				and DurRef.nilai(e) == dura:
			return true
	return false


func _mesej_equip_dura(ws) -> Dictionary:
	for i in range(ws.mesej.size() - 1, -1, -1):
		var m = ws.mesej[i]
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "equip_dura":
			return m
	return {}


func _buat_pemain() -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PemainFlashlight"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteBase"
	pemain.add_child(sprite)
	var kamera := Camera2D.new()
	kamera.name = "Camera2D"
	kamera.zoom = Vector2(0.4, 0.4)
	pemain.add_child(kamera)
	kamera.make_current()
	add_child(pemain)
	return pemain


func _buat_kekang() -> StaticBody2D:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(20.0, 600.0)
	cs.shape = r
	b.add_child(cs)
	add_child(b)
	return b


func _no_biji_visual_ok(pemain: Node) -> bool:
	var visual := pemain.get_node_or_null("FlashlightVisual")
	if visual == null:
		return false
	var kanan := visual.get_node_or_null("FlashlightKanan") as Sprite2D
	var kiri := visual.get_node_or_null("FlashlightKiri") as Sprite2D
	return kanan != null and kiri != null and kanan.texture != null \
		and kanan.texture.resource_path == PEGANG \
		and kiri.texture != null and kiri.texture.resource_path == PEGANG


## Topeng penutup mesti guna siluet peta sebenar (Image_140.png), bukan alpha
## bumbung; jalur yang bumbung legap tetapi peta lutsinar mesti ditutup.
func _topeng_siluet_ok(luas: Node) -> bool:
	var p := luas.get("penutup_luar") as ColorRect
	if p == null:
		return false
	var m := p.material as ShaderMaterial
	if m == null:
		return false
	var topeng = m.get_shader_parameter("topeng") as Texture2D
	if topeng == null or topeng.resource_path != TOPENG_PETA:
		return false
	var img: Image = topeng.get_image()
	if img == null:
		return false
	if img.is_compressed():
		img.decompress()
	if img.get_size() != Vector2i(810, 1440):
		return false
	# Titik luaran yang alpha bumbung legap tetapi peta lutsinar (tepi kiri/kanan
	# dan dekat bukaan bawah): mesti lutsinar pada topeng -> penutup legap.
	for titik_luar in [Vector2i(115, 550), Vector2i(695, 550),
			Vector2i(300, 1311), Vector2i(278, 1309)]:
		if img.get_pixelv(titik_luar).a >= 0.5:
			return false
	# Bahagian dalam sebenar (termasuk dekat bukaan bawah) kekal lutsinar.
	for titik_dalam in [Vector2i(405, 1270), Vector2i(405, 1300),
			Vector2i(360, 1340), Vector2i(228, 612)]:
		if img.get_pixelv(titik_dalam).a < 0.5:
			return false
	return true


## Penutup luar mesti aktif di dalam kawasan, legap pejal di luar topeng alpha
## siluet peta, tiada tepi lembut, dan meliputi seluruh skrin hingga melepasi tepinya.
func _penutup_ok(luas: Node, bumbung: Sprite2D, dijangka_visible: bool) -> bool:
	var p := luas.get("penutup_luar") as ColorRect
	if p == null or p.visible != dijangka_visible:
		return false
	if not dijangka_visible:
		return true
	var m := p.material as ShaderMaterial
	if m == null or m.shader == null:
		return false
	var topeng = m.get_shader_parameter("topeng")
	if not (topeng is Texture2D) or (topeng as Texture2D).resource_path != TOPENG_PETA:
		return false
	var saiz_topeng = m.get_shader_parameter("saiz_topeng")
	if not (saiz_topeng is Vector2) or (saiz_topeng as Vector2).distance_to(Vector2(810.0, 1440.0)) > 0.01:
		return false
	var inset = m.get_shader_parameter("inset_px")
	if not (inset is float) or float(inset) < 2.0 or float(inset) > 6.0:
		return false
	var warna = m.get_shader_parameter("warna_luar")
	if not (warna is Color) or (warna as Color).a < 0.999:
		return false
	var kod: String = m.shader.code
	if not kod.contains("discard") or not kod.contains("inset_px") \
			or kod.contains("smoothstep"):
		return false
	var kon := luas.get("kon_cahaya") as PointLight2D
	if kon != null and p.z_index <= kon.z_index:
		return false
	if bumbung != null and p.z_index <= bumbung.z_index:
		return false
	var asal = m.get_shader_parameter("asal_tutup")
	var ukuran = m.get_shader_parameter("ukuran_tutup")
	var kawasan = m.get_shader_parameter("kawasan_lokal")
	if not (asal is Vector2) or not (ukuran is Vector2) or not (kawasan is Vector4):
		return false
	if (asal as Vector2).distance_to(p.position) > 0.01 \
			or (ukuran as Vector2).distance_to(p.size) > 0.01:
		return false
	var k := kawasan as Vector4
	if absf(k.x + 128.0) > 0.01 or absf(k.y + 512.0) > 0.01 \
			or absf(k.z - 810.0) > 0.01 or absf(k.w - 1440.0) > 0.01:
		return false
	# Semua sudut skrin mesti berada dalam penutup dengan margin sekurang-kurangnya 64 px.
	var vp: Viewport = luas.get_viewport()
	var saiz_vp: Vector2 = vp.get_visible_rect().size
	if saiz_vp.x <= 0.0 or saiz_vp.y <= 0.0:
		return false
	var songsang: Transform2D = vp.get_canvas_transform().affine_inverse()
	var dalam_penutup := Rect2(p.position, p.size).grow(-64.0)
	for sudut in [Vector2.ZERO, Vector2(saiz_vp.x, 0.0), saiz_vp, Vector2(0.0, saiz_vp.y)]:
		var lokal: Vector2 = luas.to_local(songsang * sudut)
		if not dalam_penutup.has_point(lokal):
			return false
	return true


## Kon mesti PointLight2D yang sama mekanisme dengan bulatan: texture kon
## bergradien lembut, energy dan warna sama, bukan Polygon2D/HDR/additive tambahan.
func _kon_pointlight_ok(luas: Node, bulatan: PointLight2D, arah: Vector2, muncung: Vector2) -> bool:
	var kon := luas.get("kon_cahaya") as PointLight2D
	if kon == null or bulatan == null or not kon.visible or not bulatan.visible:
		return false
	if not (kon is PointLight2D) or kon.texture == null:
		return false
	if absf(kon.energy - bulatan.energy) > 0.001 or kon.energy > 0.85 or kon.energy < 0.5:
		return false
	if not kon.color.is_equal_approx(bulatan.color):
		return false
	if kon.color.r > 1.0 or kon.color.g > 1.0 or kon.color.b > 1.0:
		return false
	if kon.blend_mode != bulatan.blend_mode:
		return false
	if not kon.shadow_enabled or kon.shadow_item_cull_mask != 1:
		return false
	if luas.get_node_or_null("KonFlashlight") is Polygon2D:
		return false
	if kon.global_position.distance_to(muncung) > 0.1:
		return false
	if absf(wrapf(kon.global_rotation - arah.angle(), -PI, PI)) > 0.05:
		return false
	var img: Image = kon.texture.get_image()
	if img == null:
		return false
	if img.is_compressed():
		img.decompress()
	var saiz: int = img.get_width()
	if saiz != 128 or img.get_height() != 128:
		return false
	var separuh: int = saiz / 2
	if absf(kon.texture_scale - 600.0 / float(saiz)) > 0.02:
		return false
	# Gradien lembut: puncak terang, hujung pudar, luar sudut 52 darjah lutsinar.
	if img.get_pixel(separuh, separuh).a < 0.85:
		return false
	if img.get_pixel(saiz - 1, separuh).a > 0.12:
		return false
	if img.get_pixel(separuh, 0).a > 0.01:
		return false
	if img.get_pixel(separuh + 48, separuh - 34).a > 0.01:
		return false
	var tengah_alpha: float = img.get_pixel(separuh + 32, separuh).a
	var tepi_alpha: float = img.get_pixel(separuh + 30, separuh - 12).a
	if tengah_alpha <= 0.2 or tepi_alpha <= 0.0 or tepi_alpha >= tengah_alpha:
		return false
	return true


## Occluder bayang mesti mengikut sempadan poligon raycast sedia ada.
func _occluder_kon_ok(luas: Node, muncung_dunia: Vector2, min_maks: float, maks_maks: float) -> bool:
	var senarai = luas.get("_occluder_kon")
	if typeof(senarai) != TYPE_ARRAY or (senarai as Array).size() != 22:
		return false
	var poly_bentuk: PackedVector2Array = luas.get("poly_kon")
	var aktif: int = 0
	var maks: float = 0.0
	for node in senarai:
		if not (node is LightOccluder2D) or not (node as LightOccluder2D).visible:
			return false
		if (node as LightOccluder2D).occluder_light_mask != 1:
			return false
		var pol := (node as LightOccluder2D).occluder as OccluderPolygon2D
		if pol == null or pol.polygon.size() < 4:
			return false
		aktif += 1
		var pusat: Vector2 = Vector2.ZERO
		for titik in pol.polygon:
			maks = maxf(maks, luas.to_global(titik).distance_to(muncung_dunia))
			pusat += titik
		pusat /= float(pol.polygon.size())
		if poly_bentuk.size() >= 3 and Geometry2D.is_point_in_polygon(pusat, poly_bentuk):
			return false
	return aktif == 22 and maks >= min_maks and maks <= maks_maks


func _occluder_kosong_ok(luas: Node) -> bool:
	var senarai = luas.get("_occluder_kon")
	if typeof(senarai) != TYPE_ARRAY or (senarai as Array).size() != 22:
		return false
	for node in senarai:
		if not (node is LightOccluder2D) or (node as LightOccluder2D).visible:
			return false
		var pol := (node as LightOccluder2D).occluder as OccluderPolygon2D
		if pol == null or pol.polygon.size() != 0:
			return false
	return true


# ==========================================================
# SP
# ==========================================================
func _uji_sp() -> void:
	await _uji_kawasan_sp()
	await _uji_fabricator_sp()
	await _uji_resipi_dur_sp()


func _uji_kawasan_sp() -> void:
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)

	var bumbung := luas.get_node_or_null("Bumbung") as Sprite2D
	var isi := luas.get_node_or_null("Sprite2D") as Sprite2D
	_semak(bumbung != null and bumbung.texture != null
			and bumbung.texture.resource_path == BUMBUNG
			and bumbung.centered == false
			and bumbung.position == Vector2(-128, -512)
			and isi != null and bumbung.z_index > isi.z_index,
		"SP1: Bumbung guna PNG roof 810x1440 di atas layer isi TheAquaHusk")

	var pemain := _buat_pemain()
	var sprite := pemain.get_node("SpriteBase") as Node2D
	pemain.position = POS_LUAR
	luas.call("_kemas_kini", 0.0)
	_semak(bumbung.visible and not bool(luas.get("lampu_menyala"))
			and luas.get("kanvas_gelap").visible == false \
			and _penutup_ok(luas, bumbung, false),
		"SP2: Pemain luar nampak bumbung, tiada cahaya lampu dan tiada penutup luar")

	EquipRef.set_slot(pemain, "right_hand", ID, EquipRef.data_lalai(ID))
	_semak(_no_biji_visual_ok(pemain) and
			(pemain.get_node("FlashlightVisual") as Node2D).visible \
			and (pemain.get_node("FlashlightVisual/FlashlightKanan") as Sprite2D).visible \
			and not (pemain.get_node("FlashlightVisual/FlashlightKiri") as Sprite2D).visible,
		"SP3: Flashlight di Right Hand ada visual pegang kanan (sprite mendatar)")
	luas.call("_kemas_kini", 0.0)
	_semak(bumbung.visible and not bool(luas.get("lampu_menyala")),
		"SP4: Luar kawasan terang: pegang Flashlight pun lampu tak menyala")

	# Dalam kawasan tanpa Flashlight dulu: gelap, tiada bulatan/kon; luar disembunyikan.
	EquipRef.set_slot(pemain, "right_hand", "", {})
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var bulatan := luas.get("lampu_bulat") as PointLight2D
	_semak(not bumbung.visible and luas.get("kanvas_gelap").visible \
			and bulatan != null and not bulatan.visible \
			and not bool(luas.get("lampu_menyala")) \
			and not luas.get("kon_cahaya").visible \
			and _penutup_ok(luas, bumbung, true) and _topeng_siluet_ok(luas),
		"SP5: Masuk kawasan: bumbung sorok, gelap tanpa bulatan/kon, penutup luar tutup pandangan luar")

	# Kes bocor: pemain dekat bukaan bawah, kamera zoom jauh -> penutup sampai tepi skrin.
	var kamera := pemain.get_node_or_null("Camera2D") as Camera2D
	kamera.zoom = Vector2(0.1, 0.1)
	pemain.position = POS_AREA + Vector2(277.0, 758.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(_penutup_ok(luas, bumbung, true),
		"SP5b: Dekat bukaan bawah (zoom 0.1) -> penutup luar tutup pejal hingga tepi skrin")
	kamera.zoom = Vector2(0.4, 0.4)
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)

	# Sempadan gelap bawah: 120 px masuk dari tepi bawah; sisi lain kekal.
	pemain.position = POS_AREA + Vector2(277.0, 809.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(not bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and bumbung.visible and not luas.get("kanvas_gelap").visible \
			and not luas.get("penutup_luar").visible \
			and not bool(luas.get("lampu_menyala")),
		"SP5c: 119 px dari tepi bawah masih luar -> bumbung, penutup dan kegelapan belum aktif")
	pemain.position = POS_AREA + Vector2(277.0, 807.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and not bumbung.visible and luas.get("kanvas_gelap").visible \
			and luas.get("penutup_luar").visible,
		"SP5d: 121 px dari tepi bawah -> bumbung, penutup dan kegelapan aktif serentak")
	_semak(bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-127.0, 100.0))) \
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(681.0, 100.0))) \
			and bool(luas.call("dalam_kawasan", POS_AREA + Vector2(100.0, -511.0))) \
			and not bool(luas.call("dalam_kawasan", POS_AREA + Vector2(-129.0, 100.0))),
		"SP5e: Sempadan kiri/kanan/atas kawasan gelap kekal sama")
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)

	# Pegang Flashlight dalam gelap: lampu hidup automatik, kon 300 px dari muncung.
	EquipRef.set_slot(pemain, "right_hand", ID, EquipRef.data_lalai(ID))
	luas.call("_kemas_kini", 0.0)
	var m_kanan := FlashVisualRef.muncung_dunia(pemain, "right_hand")
	var asal_kanan: Vector2 = luas.get("muncung_kon")
	var poly_kanan: PackedVector2Array = luas.get("poly_kon")
	var poly_awal_kanan := luas.to_global(poly_kanan[0]) if poly_kanan.size() > 0 else Vector2.ZERO
	var arah_kanan := GunAutoRef.arah_hadap(pemain)
	_semak(bool(luas.get("lampu_menyala")) and luas.get("kon_cahaya").visible \
			and str(luas.get("tangan_flashlight")) == "right_hand" \
			and bulatan != null and bulatan.visible \
			and bulatan.texture_scale <= 0.6 and bulatan.energy <= 0.85 \
			and _kon_pointlight_ok(luas, bulatan, arah_kanan, m_kanan) \
			and _occluder_kon_ok(luas, m_kanan, 295.0, 315.0) \
			and float(luas.get("jarak_kon")) >= 299.0 and float(luas.get("jarak_kon")) <= 300.01 \
			and asal_kanan.distance_to(m_kanan) < 0.05 \
			and poly_awal_kanan.distance_to(m_kanan) < 0.05 \
			and m_kanan.distance_to(pemain.global_position) > 3.0 \
			and (m_kanan - pemain.global_position).dot(arah_kanan) > 0.0 \
			and _penutup_ok(luas, bumbung, true) \
			and DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 100,
		"SP6: Dalam gelap + pegang Flashlight: lampu hidup, kon PointLight2D 300 px sama terang/warna dengan bulatan, occluder LOS aktif")

	# Durability ikut standard Suit/Helmet: 2 setiap 60 s lampu menyala.
	luas.call("_kemas_kini", 59.0)
	_semak(DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 100,
		"SP7a: Lampu menyala 59 s -> durability kekal 100")
	luas.call("_kemas_kini", 0.5)
	var dura_selepas := DurRef.nilai(DurRef.data_alat(pemain, "right_hand"))
	luas.call("_kemas_kini", 1.0)
	_semak(dura_selepas == 100
			and DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 98,
		"SP7: Lampu menyala 60 s -> durability 100->98 (2 setiap 60 s)")
	luas.call("_kemas_kini", 30.0)
	_semak(DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 98,
		"SP7b: 30 s lagi (<60 s) -> durability kekal 98")
	pemain.position = POS_LUAR
	luas.call("_kemas_kini", 120.0)
	_semak(DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 98 \
			and bumbung.visible and not bool(luas.get("lampu_menyala")),
		"SP8: Luar kawasan: lampu padam, durability kekal 98 walau 120 s")

	# Left Hand juga sah dan visual cermin.
	pemain.position = POS_AREA + Vector2(0.0, 0.0)
	EquipRef.set_slot(pemain, "right_hand", "", {})
	EquipRef.set_slot(pemain, "left_hand", ID, EquipRef.data_lalai(ID))
	_semak(EquipRef.adalah_alat_tangan(ID) \
			and EquipRef.jenis_alat(ID) == "flashlight" \
			and EquipRef.slot_sah_untuk_id(ID, "left_hand") \
			and EquipRef.slot_sah_untuk_id(ID, "right_hand") \
			and (pemain.get_node("FlashlightVisual/FlashlightKiri") as Sprite2D).visible \
			and not (pemain.get_node("FlashlightVisual/FlashlightKanan") as Sprite2D).visible,
		"SP9: Flashlight sah di Left Hand/Right Hand dan visual ikut tangan")
	luas.call("_kemas_kini", 0.0)
	var m_kiri := FlashVisualRef.muncung_dunia(pemain, "left_hand")
	var asal_kiri: Vector2 = luas.get("muncung_kon")
	_semak(bool(luas.get("lampu_menyala")) and str(luas.get("tangan_flashlight")) == "left_hand" \
			and asal_kiri.distance_to(m_kiri) < 0.05 \
			and m_kiri.distance_to(pemain.global_position) > 3.0 \
			and m_kiri.distance_to(m_kanan) > 5.0,
		"SP10: Pegang Flashlight di Left Hand -> lampu hidup dan kon dari muncung tangan kiri")

	# Kon berhenti pada dinding layer 2 dan perabot layer 3 (tak tembus).
	# Matikan collider kawasan sementara supaya hanya penghalang ujian diukur.
	var badan_kawasan := luas.get_node_or_null("StaticBody2D2") as StaticBody2D
	if badan_kawasan != null:
		badan_kawasan.collision_layer = 0
	sprite.rotation = -PI * 0.5
	pemain.position = POS_AREA
	for lapis in [2, 3]:
		var kekang := _buat_kekang()
		kekang.collision_layer = int(lapis)
		kekang.collision_mask = 0
		kekang.position = pemain.global_position + Vector2(220.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		luas.call("_kemas_kini", 0.0)
		var m_aktif: Vector2 = luas.get("muncung_kon")
		var jarak: float = float(luas.get("jarak_kon"))
		_semak(jarak > 180.0 and jarak < 230.0 and jarak < 300.0,
			"SP11.%d: Kon Flashlight dari muncung berhenti pada lapisan %d (jarak %.1f px < 300)" % [lapis, lapis, jarak])
		var poly: PackedVector2Array = luas.get("poly_kon")
		var hujung_maks: float = 0.0
		var asal_poly_ok: bool = poly.size() > 0 and luas.to_global(poly[0]).distance_to(m_aktif) < 0.05
		for titik in poly:
			hujung_maks = maxf(hujung_maks, (luas.to_global(titik)).distance_to(m_aktif))
		var occluder_ok: bool = _occluder_kon_ok(luas, m_aktif, 180.0, 245.0)
		_semak(asal_poly_ok and hujung_maks < 230.0 and hujung_maks <= 300.01 \
				and occluder_ok and luas.get("kon_cahaya").visible,
			"SP11b.%d: Semua bucu kon dan occluder bayang tidak melepasi penghalang lapisan %d (maks %.1f px)" % [lapis, lapis, hujung_maks])
		kekang.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
	luas.call("_kemas_kini", 0.0)
	var m_bebas: Vector2 = luas.get("muncung_kon")
	var poly_bebas: PackedVector2Array = luas.get("poly_kon")
	var jauh_maks: float = 0.0
	for titik in poly_bebas:
		jauh_maks = maxf(jauh_maks, (luas.to_global(titik)).distance_to(m_bebas))
	_semak(float(luas.get("jarak_kon")) >= 299.0 and float(luas.get("jarak_kon")) <= 300.01 \
			and jauh_maks <= 300.01 and m_bebas.distance_to(pemain.global_position) > 3.0 \
			and _occluder_kon_ok(luas, m_bebas, 295.0, 315.0),
		"SP12: Tanpa penghalang kon dan occluder kembali mencapai 300 px dari muncung")

	# Durability habis -> lampu padam, item keluar ke beg (0), visual hilang.
	_set_inv([])
	EquipRef.set_dura_slot(pemain, "left_hand", 1)
	luas.call("_kemas_kini", 60.05)
	var inv: Array = get_node("/root/InventoryManager").senarai_barang
	_semak(not bool(luas.get("lampu_menyala")) \
			and not bulatan.visible and not luas.get("kon_cahaya").visible \
			and _occluder_kosong_ok(luas) \
			and EquipRef.item_slot(pemain, "left_hand") == "" \
			and EquipRef.tangan_guna(pemain, ID) == "" \
			and _ada_dura(inv, ID, 0) \
			and not (pemain.get_node("FlashlightVisual") as Node2D).visible \
			and _penutup_ok(luas, bumbung, true),
		"SP13: Durability habis 0 -> lampu, kon dan bulatan padam; Flashlight keluar ke inventori (0)")

	pemain.queue_free()
	luas.queue_free()
	await get_tree().process_frame
	_set_inv([])


func _uji_fabricator_sp() -> void:
	var fab := FABRICATOR.instantiate() as Node2D
	fab.name = "FabFlashlightSP"
	add_child(fab)
	await get_tree().process_frame
	fab.call("set_power_status", true)
	var resipi: Array = fab.get("senarai_resipi")
	_semak(resipi.size() == 13 and str(resipi[12].get("nama", "")) == "Flashlight",
		"SP14: Fabricator SP ada 13 resipi; indeks 12 Flashlight")
	var b: Array = resipi[12].get("bahan", [])
	var k: Array = resipi[12].get("keluaran", [])
	_semak(b.size() == 1 and str(b[0].get("id", "")) == STEEL \
			and int(b[0].get("kuantiti", 0)) == 1 \
			and k.size() == 1 and str(k[0].get("id", "")) == ID \
			and int(k[0].get("kuantiti", 0)) == 1 \
			and str(k[0].get("nama", "")) == "Flashlight" \
			and str(k[0].get("ikon", "")) == IKON \
			and str(k[0].get("scene_path", "")) == SCENE_ITEM,
		"SP15: Resipi Flashlight = 1 Steel -> 1 item_0047 (ikon dan scene betul)")
	_semak(str(fab.get("_senarai_nama_kad").call()).contains("KadFlashlight") \
			and fab.get_node_or_null("CanvasLayer/Pusat/MenuUI/VBoxContainer/SenaraiResipi/KadFlashlight") != null,
		"SP16: Kad Flashlight wujud dalam menu Fabricator")
	_semak(FABRICATOR_NEUTRAL_SCRIPT.NAMA_RESIPI_CRAFT == ["Basic EVA Blaster", "Steel Pickaxe", "Steel Drill"] \
			and FABRICATOR_NEUTRAL_SCRIPT.RESIPI_SERVER == [9, 10, 11],
		"SP17: Fabricator neutral kekal 3 resipi Craft [9,10,11]")

	# Craft 1 Steel -> Flashlight guna aliran Fabricator sebenar.
	_set_inv([_item(STEEL, "Steel", 1)])
	var out: Array = fab.get("inventori_perabot")
	out.clear()
	fab.call("_kemas_kini_hasil")
	fab.set("resipi_semasa", 12)
	fab.set("kuantiti_pilihan", 1)
	fab.call("_mula_craft")
	if bool(fab.get("sedang_lebur")):
		fab.call("_selesai_unit")
	_semak(_jumlah(fab.get("inventori_perabot"), ID) == 1 \
			and _jumlah(fab.get("inventori_perabot"), STEEL) == 0 \
			and get_node("/root/InventoryManager").senarai_barang.is_empty(),
		"SP18: Craft Flashlight di Fabricator makan 1 Steel dan hasil 1 Flashlight")
	# Bersihkan output craft supaya ujian Repair/Scrap bermula kosong.
	out.clear()
	fab.call("_kemas_kini_hasil")
	fab.set("sedang_lebur", false)
	fab.set("masa_berlalu", 0.0)

	# Repair di Fabricator: itemrosak 0 + 1 Steel -> 100.
	_set_inv([_item(ID, "Flashlight", 1, 0), _item(STEEL, "Steel", 2)])
	fab.call("_tukar_mod_perabot", "repair")
	fab.call("_kemas_kini_ui")
	_semak((fab.get("_senarai_dur") as Array).size() >= 1 \
			and str((fab.get("_senarai_dur") as Array)[0].get("id", "")) == ID \
			and str((fab.get("_senarai_dur") as Array)[0].get("mod", "")) == "repair",
		"SP19: Fabricator Repair senaraikan Flashlight rosak")
	fab.call("_mula_dur", 0)
	if not (fab.get("_dur_proses") as Dictionary).is_empty():
		fab.call("_proses_dur", float(fab.get("MASA_LEBUR")) + 0.1)
	var inv_r: Array = get_node("/root/InventoryManager").senarai_barang
	_semak(_ada_dura(inv_r, ID, 100) and _jumlah(inv_r, STEEL) == 1,
		"SP20: Repair Flashlight 0->100 dan tolak 1 Steel")

	# Scrap di Fabricator: hasil Steel masuk output.
	_set_inv([_item(ID, "Flashlight", 1, 50)])
	out.clear()
	fab.call("_kemas_kini_hasil")
	fab.call("_tukar_mod_perabot", "scrap")
	fab.call("_kemas_kini_ui")
	fab.call("_mula_dur", 0)
	if not (fab.get("_dur_proses") as Dictionary).is_empty():
		fab.call("_proses_dur", float(fab.get("MASA_LEBUR")) + 0.1)
	_semak(_jumlah(fab.get("inventori_perabot"), STEEL) >= 1 \
			and _jumlah(get_node("/root/InventoryManager").senarai_barang, ID) == 0,
		"SP21: Scrap Flashlight buang item dan hasil masuk output Fabricator")

	fab.queue_free()
	await get_tree().process_frame
	_set_inv([])


func _uji_resipi_dur_sp() -> void:
	var langkah_cuba := DurRef.langkah_masa_flashlight(0.0, 59.9, true)
	var langkah_60 := DurRef.langkah_masa_flashlight(0.0, 60.0, true)
	var langkah_padam := DurRef.langkah_masa_flashlight(30.0, 60.0, false)
	_semak(DurRef.ada(ID) and DurRef.ada("item_0045") \
			and DurRef.ID_FLASHLIGHT == ID \
			and DurRef.MASA_SUSUT_FLASHLIGHT == 60.0 and DurRef.SUSUT_FLASHLIGHT_DIPAKAI == 2 \
			and DurRef.MASA_SUSUT_FLASHLIGHT == DurRef.MASA_SUSUT_SUIT \
			and int(langkah_cuba.get("susut", -1)) == 0 \
			and int(langkah_60.get("susut", -1)) == 2 \
			and int(langkah_padam.get("susut", -1)) == 0 \
			and float(langkah_padam.get("masa", -1.0)) == 0.0,
		"SP22: Flashlight durable standard Suit: 2 setiap 60 s, reset bila lampu padam")
	_semak(EquipRef.nama_paparan(ID) == "Flashlight" \
			and EquipRef.data_lalai(ID).get("ikon") != null \
			and str(EquipRef.data_lalai(ID).get("ikon").resource_path) == IKON \
			and str(EquipRef.data_lalai(ID).get("scene_path")) == SCENE_ITEM,
		"SP23: Nama paparan Flashlight, ikon dan scene item betul")
	var item := preload("res://scene/Item/0047Flashlight/0047Flashlight.tscn").instantiate()
	_semak(str(item.get("id_barang")) == ID and str(item.get("nama_barang")) == "Flashlight" \
			and str(item.get("category")) == "Tool" \
			and item.get("ikon_barang") != null \
			and item.get("ikon_barang").resource_path == IKON,
		"SP24: Scene item 0047Flashlight ada id, nama, kategori Tool dan ikon")
	item.free()


# ==========================================================
# MP
# ==========================================================
func _uji_mp() -> void:
	await _uji_kawasan_mp()
	await _uji_server_mp()


func _uji_kawasan_mp() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.socket = null
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)
	var bumbung := luas.get_node_or_null("Bumbung") as Sprite2D
	var pemain := _buat_pemain()
	pemain.position = POS_LUAR
	luas.call("_kemas_kini", 0.0)
	_semak(bumbung != null and bumbung.visible and not bool(luas.get("lampu_menyala")) \
			and _penutup_ok(luas, bumbung, false),
		"MP1: Klien MP di luar nampak bumbung, tiada lampu dan tiada penutup luar")
	EquipRef.set_slot(pemain, "right_hand", ID, EquipRef.data_lalai(ID))
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var bulatan_mp := luas.get("lampu_bulat") as PointLight2D
	var m_mp := FlashVisualRef.muncung_dunia(pemain, "right_hand")
	var asal_mp: Vector2 = luas.get("muncung_kon")
	var poly_mp: PackedVector2Array = luas.get("poly_kon")
	var poly_awal_mp := luas.to_global(poly_mp[0]) if poly_mp.size() > 0 else Vector2.ZERO
	var arah_mp := GunAutoRef.arah_hadap(pemain)
	_semak(not bumbung.visible and luas.get("kanvas_gelap").visible \
			and bulatan_mp != null and bulatan_mp.visible \
			and bulatan_mp.texture_scale <= 0.6 and bulatan_mp.energy <= 0.85 \
			and _kon_pointlight_ok(luas, bulatan_mp, arah_mp, m_mp) \
			and _occluder_kon_ok(luas, m_mp, 295.0, 315.0) \
			and bool(luas.get("lampu_menyala")) and luas.get("kon_cahaya").visible \
			and float(luas.get("jarak_kon")) >= 299.0 and float(luas.get("jarak_kon")) <= 300.01 \
			and asal_mp.distance_to(m_mp) < 0.05 and poly_awal_mp.distance_to(m_mp) < 0.05 \
			and m_mp.distance_to(pemain.global_position) > 3.0 \
			and _penutup_ok(luas, bumbung, true) and _topeng_siluet_ok(luas),
		"MP2: Klien MP dalam gelap + pegang Flashlight -> kon PointLight2D 300 px sama terang/warna dengan bulatan, occluder LOS aktif, penutup luar aktif")
	# Kes bocor MP: dekat bukaan bawah dengan kamera zoom jauh.
	var kamera_mp := pemain.get_node_or_null("Camera2D") as Camera2D
	kamera_mp.zoom = Vector2(0.1, 0.1)
	pemain.position = POS_AREA + Vector2(277.0, 758.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(_penutup_ok(luas, bumbung, true) and bool(luas.get("lampu_menyala")) \
			and luas.get("kon_cahaya").visible,
		"MP2b: Klien MP dekat bukaan bawah (zoom 0.1) -> penutup luar tutup pejal hingga tepi skrin")
	kamera_mp.zoom = Vector2(0.4, 0.4)
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	# Sempadan gelap bawah sama di klien MP.
	pemain.position = POS_AREA + Vector2(277.0, 809.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(not bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and bumbung.visible and not luas.get("kanvas_gelap").visible \
			and not luas.get("penutup_luar").visible \
			and not bool(luas.get("lampu_menyala")),
		"MP2c: Klien MP 119 px dari tepi bawah masih luar -> bumbung, penutup dan kegelapan belum aktif")
	pemain.position = POS_AREA + Vector2(277.0, 807.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	_semak(bool(luas.call("dalam_kawasan", pemain.global_position)) \
			and not bumbung.visible and luas.get("kanvas_gelap").visible \
			and luas.get("penutup_luar").visible and bool(luas.get("lampu_menyala")),
		"MP2d: Klien MP 121 px dari tepi bawah -> bumbung, penutup dan kegelapan aktif serentak")
	pemain.position = POS_AREA + Vector2(100.0, 100.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 60.05)
	_semak(DurRef.nilai(DurRef.data_alat(pemain, "right_hand")) == 100,
		"MP3: Klien MP tidak ubah durability sendiri selepas 60 s; server yang autoritatif")
	# Kon tak tembus dinding di klien MP.
	var badan_kawasan := luas.get_node_or_null("StaticBody2D2") as StaticBody2D
	if badan_kawasan != null:
		badan_kawasan.collision_layer = 0
	var sprite_mp := pemain.get_node("SpriteBase") as Node2D
	sprite_mp.rotation = -PI * 0.5
	pemain.position = POS_AREA
	var kekang := _buat_kekang()
	kekang.collision_layer = 2
	kekang.collision_mask = 0
	kekang.position = pemain.global_position + Vector2(220.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	luas.call("_kemas_kini", 0.0)
	var jarak_mp: float = float(luas.get("jarak_kon"))
	var m_mp_wall: Vector2 = luas.get("muncung_kon")
	var poly_mp_wall: PackedVector2Array = luas.get("poly_kon")
	var hujung_mp: float = 0.0
	for titik in poly_mp_wall:
		hujung_mp = maxf(hujung_mp, (luas.to_global(titik)).distance_to(m_mp_wall))
	_semak(jarak_mp > 180.0 and jarak_mp < 230.0 and jarak_mp < 300.0 \
			and hujung_mp < 230.0 and hujung_mp <= 300.01 \
			and _occluder_kon_ok(luas, m_mp_wall, 180.0, 245.0) \
			and m_mp_wall.distance_to(pemain.global_position) > 3.0,
		"MP3b: Kon dan occluder klien MP dari muncung berhenti pada dinding (jarak %.1f px < 300)" % jarak_mp)
	kekang.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	EquipRef.set_dura_slot(pemain, "right_hand", 0)
	luas.call("_kemas_kini", 0.0)
	_semak(not bool(luas.get("lampu_menyala")) and not bulatan_mp.visible \
			and not luas.get("kon_cahaya").visible and not bumbung.visible \
			and _occluder_kosong_ok(luas) \
			and _penutup_ok(luas, bumbung, true),
		"MP3c: Durability 0 di klien MP -> lampu, kon, occluder dan bulatan padam; penutup luar kekal")
	EquipRef.set_dura_slot(pemain, "right_hand", 100)
	pemain.position = POS_LUAR
	luas.call("_kemas_kini", 0.0)
	_semak(bumbung.visible and not bool(luas.get("lampu_menyala")) \
			and not bulatan_mp.visible and _penutup_ok(luas, bumbung, false),
		"MP4: Klien MP keluar kawasan -> bumbung kembali, lampu/bulatan padam, penutup luar sorok")
	pemain.queue_free()
	luas.queue_free()
	await get_tree().process_frame
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false


func _uji_server_mp() -> void:
	var email := "flashlight.mp@shootingstar.test"
	var resipi: Array = SERVER_RESIPI.FABRICATOR_RESIPI
	_semak(resipi.size() == 13 and str(resipi[12].get("nama", "")) == "Flashlight",
		"MP5: Server MP ada 13 resipi; indeks 12 Flashlight")
	var b: Array = resipi[12].get("bahan", [])
	var k: Array = resipi[12].get("keluaran", [])
	_semak(b.size() == 1 and str(b[0].get("id", "")) == STEEL \
			and int(b[0].get("kuantiti", 0)) == 1 \
			and k.size() == 1 and str(k[0].get("id", "")) == ID \
			and str(k[0].get("nama", "")) == "Flashlight" \
			and str(k[0].get("ikon", "")) == IKON \
			and str(k[0].get("scene_path", "")) == SCENE_ITEM,
		"MP6: Resipi server Flashlight = 1 Steel -> 1 item_0047 sepadan SP")
	var langkah_mp := DurRef.langkah_masa_flashlight(0.0, 60.0, true)
	var langkah_mp_padam := DurRef.langkah_masa_flashlight(30.0, 60.0, false)
	_semak(DurRef.MASA_SUSUT_FLASHLIGHT == 60.0 and DurRef.SUSUT_FLASHLIGHT_DIPAKAI == 2 \
			and int(langkah_mp.get("susut", -1)) == 2 \
			and int(langkah_mp_padam.get("susut", -1)) == 0 \
			and float(langkah_mp_padam.get("masa", -1.0)) == 0.0,
		"MP6b: Timer Flashlight MP = 2 durability setiap 60 s, reset bila lampu padam")

	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	srv._klien = {1: {
		"email": email, "pos": Vector2.ZERO, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {}, "tool_weapon_dura": {}, "tool_weapon_uid": {},
		"equip_rev": 0, "pos_dihantar": false,
	}}
	srv._inventori_klien = {email: [_srv_item(STEEL, "Steel", 1)]}
	srv._fabricator_pemain = []
	srv._fabricator_neutral = []
	var fab: Dictionary = srv.call("_fabricator_pemain_default")
	fab["x"] = 10.0
	fab["y"] = 20.0
	fab["hp"] = 10
	srv._fabricator_pemain = [fab]
	srv.call("_fabricator_pemain_aksi", 1,
		{"aksi": "craft", "resipi": 12, "kuantiti": 1, "x": 10.0, "y": 20.0},
		Vector2(10.0, 20.0), fab, email)
	_semak(bool(fab.get("sedang", false)) and int(fab.get("baki", 0)) == 1,
		"MP7: Server MP mula craft Flashlight (resipi 12)")
	srv.call("_tick_fabricator_pemain", 1.6)
	var jumlah_out: int = _jumlah(fab.get("hasil", []), ID)
	_semak(jumlah_out == 1 and _jumlah(srv.call("_konteks_inventori_email", email), STEEL) == 0,
		"MP8: Server MP siapkan 1 Flashlight guna 1 Steel")
	srv.call("_fabricator_pemain_aksi", 1,
		{"aksi": "ambil", "id": ID, "x": 10.0, "y": 20.0},
		Vector2(10.0, 20.0), fab, email)
	var inv: Array = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv, ID, 100) and jumlah_out == 1 and (fab.get("hasil", []) as Array).is_empty(),
		"MP9: Ambil hasil craft -> Flashlight durability 100 dalam inventori")

	# Equip Right Hand, kemudian Left Hand.
	var uid_fl: String = ""
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID:
			uid_fl = DurRef.uid(e)
			break
	srv.call("_equip_aksi", 1, {"id": ID, "slot": "right_hand", "pakai": true,
		"durability": 100, "uid": uid_fl})
	_semak(str((srv._klien[1].get("tool_weapon", {}) as Dictionary).get("right_hand", "")) == ID \
			and int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("right_hand", -1)) == 100 \
			and _jumlah(srv.call("_konteks_inventori_email", email), ID) == 0,
		"MP10: Server MP equip Flashlight ke Right Hand (durability 100)")
	srv.call("_equip_aksi", 1, {"id": ID, "slot": "right_hand", "pakai": false})
	inv = srv.call("_konteks_inventori_email", email)
	uid_fl = ""
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID:
			uid_fl = DurRef.uid(e)
			break
	srv.call("_equip_aksi", 1, {"id": ID, "slot": "left_hand", "pakai": true,
		"durability": 100, "uid": uid_fl})
	_semak(str((srv._klien[1].get("tool_weapon", {}) as Dictionary).get("left_hand", "")) == ID,
		"MP11: Server MP equip Flashlight ke Left Hand")
	var norm: Dictionary = srv.call("_normalis_tool_weapon_mp",
		{"left_hand": ID, "right_hand": ID})
	_semak(str(norm.get("left_hand", "")) == ID and str(norm.get("right_hand", "")) == ID,
		"MP12: Normalisasi tool_weapon MP kekalkan Flashlight di kedua tangan")

	# Durability turun melalui dur_guna; habis 0 -> slot kosong, item ke beg (0).
	ws.mesej.clear()
	srv.call("_dur_guna", 1, {"jenis": "senjata", "slot": "left_hand", "n": 2})
	var msg1: Dictionary = _mesej_equip_dura(ws)
	_semak(int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("left_hand", -1)) == 98 \
			and int((((msg1.get("equip_dura", {}) as Dictionary).get("tool_weapon", {}) as Dictionary)).get("left_hand", -1)) == 98,
		"MP13: Server MP turunkan durability Flashlight 100->98 (2 setiap 60 s) dan hantar equip_dura")
	srv._klien[1]["tool_weapon_dura"]["left_hand"] = 1
	ws.mesej.clear()
	srv.call("_dur_guna", 1, {"jenis": "senjata", "slot": "left_hand", "n": 2})
	inv = srv.call("_konteks_inventori_email", email)
	_semak(not (srv._klien[1].get("tool_weapon", {}) as Dictionary).has("left_hand") \
			and _ada_dura(inv, ID, 0) \
			and int((srv._klien[1].get("tool_weapon_dura", {}) as Dictionary).get("left_hand", -1)) == -1,
		"MP14: Flashlight habis 0 -> auto-unequip dan pulang ke inventori (0)")

	# Repair di Fabricator MP: 1 Steel -> 100.
	var uid_rosak := ""
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == ID:
			uid_rosak = DurRef.uid(e)
			break
	srv._inventori_klien = {email: [
		_srv_item(ID, "Flashlight", 1, 0),
		_srv_item(STEEL, "Steel", 2),
	]}
	# Kekalkan uid supaya padanan repair tepat.
	for e in srv._inventori_klien[email]:
		if str(e.get("id", "")) == ID and uid_rosak != "":
			e["uid"] = uid_rosak
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1,
		{"id": ID, "durability": 0, "sumber": "pemain", "x": 10.0, "y": 20.0, "uid": uid_rosak},
		"repair")
	inv = srv.call("_konteks_inventori_email", email)
	_semak(_ada_dura(inv, ID, 100) and _jumlah(inv, STEEL) == 1,
		"MP15: Repair Flashlight di Fabricator MP 0->100 dan tolak 1 Steel")

	# Scrap di Fabricator MP: hasil Steel masuk output kongsi.
	srv._inventori_klien = {email: [_srv_item(ID, "Flashlight", 1, 50)]}
	fab["hasil"] = []
	var blok_kosong: Array = srv.get("_fabricator_pemain")
	blok_kosong[0] = fab
	ws.mesej.clear()
	srv.call("_dur_repair_scrap", 1,
		{"id": ID, "durability": 50, "sumber": "pemain", "x": 10.0, "y": 20.0},
		"scrap")
	inv = srv.call("_konteks_inventori_email", email)
	var fab2: Dictionary = srv.call("_fabricator_pemain_cari", Vector2(10.0, 20.0))
	_semak(_jumlah(inv, ID) == 0 and _jumlah(fab2.get("hasil", []), STEEL) >= 1,
		"MP16: Scrap Flashlight di Fabricator MP hasil Steel masuk output kongsi")
	srv.free()


# ==========================================================
# JALAN
# ==========================================================
func _jalan() -> void:
	await get_tree().process_frame
	if _mod_mp:
		await _uji_mp()
	else:
		await _uji_sp()
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		inv.set("_memulihkan", true)
		inv.set("senarai_barang", _simpan_inv.duplicate(true))
		inv.set("_memulihkan", false)
	if _sd_inv != null:
		var f := FileAccess.open("user://pemain_inventori.json", FileAccess.WRITE)
		if f != null:
			f.store_buffer(_sd_inv)
			f.close()
	_pulih_fail_server()
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
