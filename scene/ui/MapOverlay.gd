extends CanvasLayer
class_name MapOverlay

# ==========================================================
# RADAR MAP (Part A + Part B + Part C)
# Panel overlay dalam HUD. Permainan TIDAK dipause; pemain dan mob
# terus bergerak. Radar scan grid dalam radius RADIUS_SCAN sekitar
# pemain. Rekod kawasan dilalui disimpan ikut pemain: fail JSON lokal
# untuk SP, dan server (ikut email) untuk MP. Data rosak diabaikan.
# Part C: outline objek dari tekstur sprite (cache), sempadan kuning,
# kon pandang ikut arah pemain dan penanda pemain di tengah map.
# ==========================================================

const WARNA_AKSEN: Color = Color("67cdeb")
const WARNA_TEKS: Color = Color("b9efff")
const RADIUS_SCAN: float = 420.0
const SAIZ_SEL: float = 20.0
const RADIUS_PAPARAN: float = 480.0
const SELANG_SCAN: float = 0.12
const SELANG_SIMPAN: float = 10.0
const FAIL_RADAR_LOKAL := "user://pemain_radar.json"
const DATA_SEL_MAKS: int = 50000
const WARNA_SEMPADAN: Color = Color("ffd633")
const WARNA_OBJEK: Color = Color(0.82, 0.97, 1.0, 0.96)
const SELANG_OBJEK: float = 0.75
const SELANG_LUKIS: float = 0.06
const OUTLINE_CACHE_MAKS: int = 512
const KON_PANJANG: float = 54.0
const KON_SEMI_SUDUT: float = 0.52
## Kumpulan objek dunia yang dilukis outline di atas radar.
const GRUP_OBJEK := [
	"Meteorit", "MeteoritLombongMP", "Asteroid", "Furniture", "PerabotNeutral",
	"Spaceship", "BegBarang", "BatuLombong", "BungaNektar", "KristalMadu",
	"SarangLebah", "Lebah", "enemy", "enemies", "enemy_mp", "Raider",
	"miniboss", "Storage", "Smelter", "Relau", "Turret", "PowerInverter",
	"ResearchTable", "Kitchen", "Pintu", "SolarModule", "SpaceFactory",
	"Drone", "DroneDeployer", "Mayat", "StesenCas",
]

var _pemain: Node2D = null
var _id_pemain: int = 0
var _terbuka: bool = false
## Rekod kawasan dilalui dalam memori: Vector2i sel -> true.
var _dilalui: Dictionary = {}
var _masa_scan: float = 0.0
var _pos_scan: Vector2 = Vector2.INF
var _masa_simpan: float = 0.0
var _kotor: bool = false
var _multiplayer: bool = false
## Part C: cache outline tekstur dan senarai objek berdekatan.
var _cache_outline: Dictionary = {}
var _senarai_objek: Array = []
var _masa_objek: float = 0.0
var _masa_lukis: float = 0.0
var _pos_lukis: Vector2 = Vector2.INF
var _arah_lukis: Vector2 = Vector2.UP
var _arah_pandang: Vector2 = Vector2.UP

var _akar: PanelContainer
var _kanvas: Control
var _butang_tutup: Button


func _init() -> void:
	name = "MapOverlay"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_multiplayer = NetworkManager.aktif
	_bina_ui()
	set_process(true)
	if _multiplayer:
		if not NetworkManager.init_received.is_connected(_on_init_radar):
			NetworkManager.init_received.connect(_on_init_radar)
		_terapkan_data_radar(NetworkManager.radar_tersimpan, true)
	else:
		_muat_radar_lokal()


# ==========================================================
# UI
# ==========================================================
func _bina_ui() -> void:
	_akar = PanelContainer.new()
	_akar.name = "Akar"
	_akar.anchor_left = 0.0
	_akar.anchor_top = 0.0
	_akar.anchor_right = 0.0
	_akar.anchor_bottom = 0.0
	_akar.offset_left = 8.0
	_akar.offset_top = 96.0
	_akar.offset_right = 224.0
	_akar.offset_bottom = 338.0
	_akar.mouse_filter = Control.MOUSE_FILTER_STOP
	_akar.visible = false
	var gaya := StyleBoxFlat.new()
	gaya.bg_color = Color(0.02, 0.06, 0.09, 0.94)
	gaya.border_color = WARNA_SEMPADAN
	gaya.set_border_width_all(2)
	gaya.set_corner_radius_all(6)
	gaya.content_margin_left = 8.0
	gaya.content_margin_right = 8.0
	gaya.content_margin_top = 6.0
	gaya.content_margin_bottom = 6.0
	_akar.add_theme_stylebox_override("panel", gaya)
	add_child(_akar)

	var susun := VBoxContainer.new()
	susun.add_theme_constant_override("separation", 4)
	_akar.add_child(susun)

	var baris := HBoxContainer.new()
	baris.add_theme_constant_override("separation", 6)
	susun.add_child(baris)

	var tajuk := Label.new()
	tajuk.text = "RADAR"
	tajuk.add_theme_font_size_override("font_size", 11)
	tajuk.add_theme_color_override("font_color", WARNA_TEKS)
	tajuk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	baris.add_child(tajuk)

	var jarak := Control.new()
	jarak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jarak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	baris.add_child(jarak)

	_butang_tutup = Button.new()
	_butang_tutup.name = "ButangTutup"
	_butang_tutup.text = "TUTUP"
	_butang_tutup.focus_mode = Control.FOCUS_NONE
	_butang_tutup.add_theme_font_size_override("font_size", 9)
	_butang_tutup.add_theme_color_override("font_color", WARNA_AKSEN)
	_butang_tutup.pressed.connect(tutup)
	baris.add_child(_butang_tutup)

	_kanvas = Control.new()
	_kanvas.name = "KanvasRadar"
	_kanvas.custom_minimum_size = Vector2(200.0, 188.0)
	_kanvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kanvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kanvas.clip_contents = true
	_kanvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kanvas.draw.connect(_lukis_radar)
	susun.add_child(_kanvas)

	var petunjuk := Label.new()
	petunjuk.text = "Gelap = belum dilalui"
	petunjuk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	petunjuk.add_theme_font_size_override("font_size", 7)
	petunjuk.add_theme_color_override("font_color", Color(WARNA_TEKS, 0.75))
	petunjuk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	susun.add_child(petunjuk)


# ==========================================================
# BUKA / TUTUP
# ==========================================================
func terbuka() -> bool:
	return _terbuka


## Buka panel radar. Parameter kamera/hud dikekalkan untuk keserasian
## panggilan lama; radar kini tidak menukar kamera dan tidak pause game.
func buka(kamera_peta = null, kamera_pemain = null, hud = null,
		pusat: Vector2 = Vector2.ZERO, pemain: Node2D = null) -> void:
	if _terbuka:
		return
	var calon: Node2D = null
	if pemain != null and is_instance_valid(pemain):
		calon = pemain
	elif kamera_peta is Node2D and kamera_pemain == null and hud == null:
		calon = kamera_peta
	elif is_instance_valid(kamera_pemain) and kamera_pemain.get_parent() is Node2D:
		calon = kamera_pemain.get_parent() as Node2D
	if calon != null:
		_pemain = calon
	elif not is_instance_valid(_pemain):
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			_pemain = p as Node2D
	if is_instance_valid(_pemain):
		var id_baru := int(_pemain.get_instance_id())
		if _id_pemain != 0 and _id_pemain != id_baru:
			# Rekod ikut pemain sendiri; jangan bawa rekod pemain lain.
			_dilalui.clear()
		_id_pemain = id_baru
		_rekod_scan()
	_terbuka = true
	_akar.visible = true
	if is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func tutup() -> void:
	if not _terbuka:
		return
	_terbuka = false
	if is_instance_valid(_akar):
		_akar.visible = false
	if _kotor:
		simpan_sekarang()


func _exit_tree() -> void:
	if _kotor:
		simpan_sekarang()


# ==========================================================
# INPUT
# ==========================================================
func _input(event: InputEvent) -> void:
	if not _terbuka:
		return
	if event.is_action_pressed("ui_cancel"):
		tutup()
		get_viewport().set_input_as_handled()


# ==========================================================
# SCAN RADAR (memori sesi sahaja)
# ==========================================================
func _process(delta: float) -> void:
	if not is_instance_valid(_pemain):
		var p := get_tree().get_first_node_in_group("Player")
		if p is Node2D:
			_pemain = p as Node2D
		else:
			return
	_masa_scan += delta
	if _pos_scan == Vector2.INF or _masa_scan >= SELANG_SCAN:
		_masa_scan = 0.0
		_rekod_scan()
	_masa_simpan += delta
	if _kotor and _masa_simpan >= SELANG_SIMPAN:
		_masa_simpan = 0.0
		simpan_sekarang()
	if _terbuka and is_instance_valid(_kanvas):
		# Jangan lukis semula setiap frame: hanya bila posisi/arah berubah
		# dan hadkan kadar, sementara outline objek diambil dari cache.
		_masa_lukis += delta
		_masa_objek += delta
		if _masa_objek >= SELANG_OBJEK:
			_masa_objek = 0.0
			_segarkan_objek()
		var pos_kini: Vector2 = _pemain.global_position
		var arah_kini: Vector2 = arah_pandang_pemain()
		var berubah := _pos_lukis == Vector2.INF \
				or _pos_lukis.distance_squared_to(pos_kini) > 0.25 \
				or absf(_arah_lukis.angle_to(arah_kini)) > 0.02
		if berubah and _masa_lukis >= SELANG_LUKIS:
			_masa_lukis = 0.0
			_kanvas.queue_redraw()


func _rekod_scan() -> void:
	if not is_instance_valid(_pemain):
		return
	var pos: Vector2 = _pemain.global_position
	var tengah := Vector2i(floori(pos.x / SAIZ_SEL), floori(pos.y / SAIZ_SEL))
	var jejari := int(ceil(RADIUS_SCAN / SAIZ_SEL)) + 1
	var r2: float = RADIUS_SCAN * RADIUS_SCAN
	var berubah := false
	for dx in range(-jejari, jejari + 1):
		for dy in range(-jejari, jejari + 1):
			var sel := Vector2i(tengah.x + dx, tengah.y + dy)
			if _dilalui.has(sel):
				continue
			var pusat := Vector2((float(sel.x) + 0.5) * SAIZ_SEL,
				(float(sel.y) + 0.5) * SAIZ_SEL)
			if pusat.distance_squared_to(pos) <= r2:
				_dilalui[sel] = true
				berubah = true
	_pos_scan = pos
	if berubah:
		_kotor = true
		if _terbuka and is_instance_valid(_kanvas):
			_kanvas.queue_redraw()


func radius_scan() -> float:
	return RADIUS_SCAN


func sel_diterokai(pos_dunia: Vector2) -> bool:
	var sel := Vector2i(floori(pos_dunia.x / SAIZ_SEL), floori(pos_dunia.y / SAIZ_SEL))
	return _dilalui.has(sel)


func bilangan_sel_diterokai() -> int:
	return _dilalui.size()


func kosongkan_rekod() -> void:
	_dilalui.clear()
	_pos_scan = Vector2.INF
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func paksa_scan() -> void:
	_rekod_scan()


# ==========================================================
# SIMPAN / MUAT RADAR (Part B)
# ==========================================================
func data_radar() -> Array:
	var hasil: Array = []
	for sel in _dilalui.keys():
		if typeof(sel) == TYPE_VECTOR2I:
			hasil.append(sel.x)
			hasil.append(sel.y)
	return hasil


## Baca senarai sel [x,y,x,y...] dengan selamat. Data rosak -> kosong.
func _baca_sel(mentah) -> Dictionary:
	var hasil: Dictionary = {}
	if typeof(mentah) != TYPE_ARRAY:
		return hasil
	if mentah.size() % 2 != 0 or mentah.size() > DATA_SEL_MAKS * 2:
		return hasil
	for i in range(0, mentah.size(), 2):
		var x = mentah[i]
		var y = mentah[i + 1]
		if not ((typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT) \
				and (typeof(y) == TYPE_INT or typeof(y) == TYPE_FLOAT)):
			return {}
		var fx := float(x)
		var fy := float(y)
		if not is_finite(fx) or not is_finite(fy) or absf(fx) > 100000.0 or absf(fy) > 100000.0:
			return {}
		hasil[Vector2i(int(fx), int(fy))] = true
	return hasil


func _terapkan_data_radar(mentah, ganti: bool) -> void:
	var sel := _baca_sel(mentah)
	if ganti:
		_dilalui = sel
	else:
		for k in sel.keys():
			_dilalui[k] = true
	_pos_scan = Vector2.INF
	if _terbuka and is_instance_valid(_kanvas):
		_kanvas.queue_redraw()


func muat_data_radar(mentah) -> void:
	_terapkan_data_radar(mentah, true)


func _kunci_lokal() -> String:
	var sm := get_node_or_null("/root/SaveManager")
	var slot := ""
	if sm != null:
		slot = str(sm.get("slot_aktif"))
	if slot != "":
		return "slot:" + slot
	return "lokal"


func _muat_radar_lokal() -> void:
	if not FileAccess.file_exists(FAIL_RADAR_LOKAL):
		return
	var f := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.READ)
	if f == null:
		return
	var teks := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(teks) != OK or typeof(j.data) != TYPE_DICTIONARY:
		# Fail rosak: mula kosong, jangan crash.
		_dilalui.clear()
		return
	_terapkan_data_radar(j.data.get(_kunci_lokal(), []), true)


func _simpan_radar_lokal() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(FAIL_RADAR_LOKAL):
		var f0 := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.READ)
		if f0 != null:
			var j0 := JSON.new()
			var ok0 := j0.parse(f0.get_as_text()) == OK
			f0.close()
			if ok0 and typeof(j0.data) == TYPE_DICTIONARY:
				data = j0.data
	data[_kunci_lokal()] = data_radar()
	var f := FileAccess.open(FAIL_RADAR_LOKAL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


## Simpan sekarang (dipanggil berkala, masa tutup peta, atau keluar dunia).
func simpan_sekarang() -> void:
	if _multiplayer:
		if NetworkManager.is_ready and str(NetworkManager.get("user_id")) != "":
			NetworkManager.send({"type": "radar_simpan", "sel": data_radar()})
			_kotor = false
		return
	_simpan_radar_lokal()
	_kotor = false


func _on_init_radar(_data) -> void:
	if not _multiplayer:
		return
	# Init/reconnect server: gabung sel server dengan memori semasa supaya
	# tiada rekod hilang dan rekod pemain lain tidak bercampur.
	_terapkan_data_radar(NetworkManager.radar_tersimpan, false)


# ==========================================================
# PART C: OUTLINE OBJEK, KON PANDANG, PENANDA
# ==========================================================
## Arah pandang semasa pemain. Utamakan sprite aktif yang diputar oleh
## state pemain; fallback kepada halaju, kemudian arah terakhir.
func arah_pandang_pemain() -> Vector2:
	if is_instance_valid(_pemain):
		var spr_angkasa := _pemain.get_node_or_null("SpriteAngkasa") as Node2D
		if spr_angkasa != null and spr_angkasa.visible:
			var a := Vector2.UP.rotated(spr_angkasa.rotation)
			if a.length_squared() > 0.0001:
				return a.normalized()
		var spr_base := _pemain.get_node_or_null("SpriteBase") as Node2D
		if spr_base != null and spr_base.visible:
			var b := Vector2.DOWN.rotated(spr_base.rotation)
			if b.length_squared() > 0.0001:
				return b.normalized()
		var vel = _pemain.get("velocity")
		if typeof(vel) == TYPE_VECTOR2 and (vel as Vector2).length_squared() > 1.0:
			return (vel as Vector2).normalized()
	return _arah_pandang


func _cari_sprite_objek(nod: Node) -> Node:
	if nod is Sprite2D:
		var s0 := nod as Sprite2D
		if s0.visible and s0.texture != null:
			return s0
	elif nod is AnimatedSprite2D:
		var a0 := nod as AnimatedSprite2D
		if a0.visible and a0.sprite_frames != null:
			return a0
	var terbaik: Node = null
	var luas_terbaik: float = -1.0
	for anak in nod.get_children():
		if anak is Sprite2D:
			var spr := anak as Sprite2D
			if not spr.visible or spr.texture == null:
				continue
			var nama := spr.name.to_lower()
			if nama.contains("crack") or nama.contains("retak") or nama.contains("preview") \
					or nama.contains("glow") or nama.contains("shield") or nama.contains("spark"):
				continue
			var luas := float(spr.texture.get_width() * spr.texture.get_height())
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = spr
		elif anak is AnimatedSprite2D:
			var asp := anak as AnimatedSprite2D
			if not asp.visible or asp.sprite_frames == null:
				continue
			var tex := _tekstur_anak_animasi(asp)
			var luas := float(tex.get_width() * tex.get_height()) if tex != null else 0.0
			if luas > luas_terbaik:
				luas_terbaik = luas
				terbaik = asp
	if terbaik != null:
		return terbaik
	for anak in nod.get_children():
		if anak is Node2D and not (anak is Sprite2D) and not (anak is AnimatedSprite2D):
			var dalam := _cari_sprite_objek(anak)
			if dalam != null:
				return dalam
	return null


## Segarkan senarai objek berdekatan (bukan setiap frame).
func _segarkan_objek() -> void:
	_senarai_objek.clear()
	if not is_inside_tree() or not is_instance_valid(_pemain):
		return
	var pos: Vector2 = _pemain.global_position
	var maks: float = RADIUS_PAPARAN * 1.35
	var dilihat: Dictionary = {}
	for g in GRUP_OBJEK:
		for n in get_tree().get_nodes_in_group(g):
			if not is_instance_valid(n) or not (n is Node2D):
				continue
			if (n as Node2D).is_in_group("Player"):
				continue
			if not (n as Node2D).is_visible_in_tree():
				continue
			var nid := int(n.get_instance_id())
			if dilihat.has(nid):
				continue
			if (n as Node2D).global_position.distance_squared_to(pos) > maks * maks:
				continue
			var spr := _cari_sprite_objek(n)
			if spr == null:
				continue
			dilihat[nid] = true
			_senarai_objek.append({"nod": n, "sprite": spr})
	if _terbuka and is_instance_valid(_kanvas) and not _senarai_objek.is_empty():
		_kanvas.queue_redraw()


func _tekstur_anak_animasi(spr: AnimatedSprite2D) -> Texture2D:
	if spr.sprite_frames == null or spr.sprite_frames.get_animation_names().is_empty():
		return null
	var anim := spr.animation
	if not spr.sprite_frames.has_animation(anim):
		anim = spr.sprite_frames.get_animation_names()[0]
	var kira: int = spr.sprite_frames.get_frame_count(anim)
	if kira <= 0:
		return null
	var idx: int = clampi(spr.frame, 0, kira - 1)
	return spr.sprite_frames.get_frame_texture(anim, idx)


## Poligon outline dalam koordinat lokal sprite (dari alpha tekstur, bukan
## kotak collision). Hasil di-cache ikut tekstur/frame/offset/flip.
func _poligon_untuk_sprite(spr: Node) -> Array:
	if spr == null or not is_instance_valid(spr):
		return []
	var tex: Texture2D = null
	var pangkal := Rect2()
	var saiz_penuh := Vector2.ZERO
	var centered := true
	var offset := Vector2.ZERO
	var flip_h := false
	var flip_v := false
	var jenis := ""
	if spr is Sprite2D:
		var s := spr as Sprite2D
		tex = s.texture
		if tex == null:
			return []
		jenis = "S"
		centered = s.centered
		offset = s.offset
		flip_h = s.flip_h
		flip_v = s.flip_v
		saiz_penuh = tex.get_size()
		pangkal = Rect2(Vector2.ZERO, saiz_penuh)
		if s.region_enabled:
			pangkal = s.region_rect
		elif s.hframes > 1 or s.vframes > 1:
			var fw := saiz_penuh.x / float(maxi(s.hframes, 1))
			var fh := saiz_penuh.y / float(maxi(s.vframes, 1))
			var koor := s.frame_coords
			pangkal = Rect2(Vector2(koor.x * fw, koor.y * fh), Vector2(fw, fh))
	elif spr is AnimatedSprite2D:
		var a := spr as AnimatedSprite2D
		tex = _tekstur_anak_animasi(a)
		if tex == null:
			return []
		jenis = "A"
		centered = a.centered
		offset = a.offset
		flip_h = a.flip_h
		flip_v = a.flip_v
		saiz_penuh = tex.get_size()
		pangkal = Rect2(Vector2.ZERO, saiz_penuh)
	else:
		return []
	var kunci := "%s|%d|%s|%s|%s|%s|%s" % [jenis, int(tex.get_instance_id()),
		str(pangkal), str(centered), str(offset), str(flip_h), str(flip_v)]
	if _cache_outline.has(kunci):
		return _cache_outline[kunci]
	var img: Image = tex.get_image()
	if img == null:
		return []
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var rp := Rect2i(int(pangkal.position.x), int(pangkal.position.y),
		int(pangkal.size.x), int(pangkal.size.y))
	if rp.position != Vector2i.ZERO or rp.size != img.get_size():
		if rp.size.x <= 0 or rp.size.y <= 0:
			return []
		img = img.get_region(rp)
	var saiz := Vector2(img.get_width(), img.get_height())
	var bm := BitMap.new()
	bm.create_from_image_alpha(img, 0.2)
	var mentah := bm.opaque_to_polygons(Rect2(Vector2.ZERO, saiz), 1.0)
	var poligon: Array = []
	for p in mentah:
		if p.size() < 3:
			continue
		var lokal := PackedVector2Array()
		for titik in p:
			var q: Vector2 = titik
			if flip_h:
				q.x = saiz.x - q.x
			if flip_v:
				q.y = saiz.y - q.y
			if centered:
				q -= saiz * 0.5
			q += offset
			lokal.append(q)
		poligon.append(lokal)
	if _cache_outline.size() >= OUTLINE_CACHE_MAKS:
		_cache_outline.clear()
	_cache_outline[kunci] = poligon
	return poligon


func _lukis_objek(pos: Vector2, tengah: Vector2, skala: float, w: float, h: float) -> void:
	if _senarai_objek.is_empty():
		return
	var tebal: float = 1.15
	for e in _senarai_objek:
		var nod = e.get("nod")
		var spr = e.get("sprite")
		if not is_instance_valid(nod) or not is_instance_valid(spr):
			continue
		if spr is CanvasItem and not (spr as CanvasItem).is_visible_in_tree():
			continue
		var pos_obj: Vector2 = (nod as Node2D).global_position
		var sel := Vector2i(floori(pos_obj.x / SAIZ_SEL), floori(pos_obj.y / SAIZ_SEL))
		if not _dilalui.has(sel):
			continue
		var layar_obj := tengah + (pos_obj - pos) * skala
		if layar_obj.x < -80.0 or layar_obj.x > w + 80.0 \
				or layar_obj.y < -80.0 or layar_obj.y > h + 80.0:
			continue
		var poligon: Array = _poligon_untuk_sprite(spr)
		if poligon.is_empty():
			continue
		var xf: Transform2D = (spr as Node2D).global_transform
		for p in poligon:
			if p.size() < 3:
				continue
			var layar := PackedVector2Array()
			layar.resize(p.size() + 1)
			for i in range(p.size()):
				var wp: Vector2 = xf * p[i]
				layar[i] = tengah + (wp - pos) * skala
			layar[p.size()] = layar[0]
			_kanvas.draw_polyline(layar, WARNA_OBJEK, tebal, true)


func _lukis_kon_pandang(tengah: Vector2, arah: Vector2) -> void:
	if arah.length_squared() < 0.0001:
		arah = Vector2.UP
	arah = arah.normalized()
	var sudut: float = arah.angle()
	var titik := PackedVector2Array()
	titik.append(tengah)
	var langkah := 8
	for i in range(langkah + 1):
		var t: float = lerpf(-KON_SEMI_SUDUT, KON_SEMI_SUDUT, float(i) / float(langkah))
		titik.append(tengah + Vector2.from_angle(sudut + t) * KON_PANJANG)
	_kanvas.draw_colored_polygon(titik, Color(0.55, 0.92, 1.0, 0.20))
	var garis := PackedVector2Array([
		tengah + Vector2.from_angle(sudut - KON_SEMI_SUDUT) * KON_PANJANG,
		tengah,
		tengah + Vector2.from_angle(sudut + KON_SEMI_SUDUT) * KON_PANJANG,
	])
	_kanvas.draw_polyline(garis, Color(0.65, 0.95, 1.0, 0.65), 1.0, true)


func _lukis_penanda_pemain(tengah: Vector2, arah: Vector2) -> void:
	_kanvas.draw_circle(tengah, 5.2, Color(0.02, 0.08, 0.11, 0.95))
	_kanvas.draw_arc(tengah, 5.2, 0.0, TAU, 20, Color(0.82, 0.97, 1.0, 0.95), 1.4, true)
	_kanvas.draw_circle(tengah, 3.0, WARNA_AKSEN)
	if arah.length_squared() > 0.0001:
		var d: Vector2 = arah.normalized()
		var sisi := d.orthogonal() * 2.2
		var hujung := tengah + d * 8.0
		_kanvas.draw_colored_polygon(PackedVector2Array([
			hujung, tengah - d * 1.0 + sisi, tengah - d * 1.0 - sisi,
		]), Color(0.90, 1.0, 1.0, 0.98))


func bilangan_cache_outline() -> int:
	return _cache_outline.size()


func senarai_objek_radar() -> Array:
	return _senarai_objek.duplicate()


func _lukis_radar() -> void:
	if not is_instance_valid(_kanvas):
		return
	var w: float = _kanvas.size.x
	var h: float = _kanvas.size.y
	if w <= 0.0 or h <= 0.0:
		return
	_kanvas.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.01, 0.025, 0.04, 1.0))
	if not is_instance_valid(_pemain):
		_kanvas.draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), WARNA_SEMPADAN, false, 2.0)
		return
	var pos: Vector2 = _pemain.global_position
	var tengah := Vector2(w * 0.5, h * 0.5)
	var skala: float = minf(w, h) / (2.0 * RADIUS_PAPARAN)
	if skala <= 0.0:
		return
	var asal_dunia := pos - tengah / skala
	var akhir_dunia := pos + (Vector2(w, h) - tengah) / skala
	var min_x := floori(asal_dunia.x / SAIZ_SEL)
	var max_x := floori(akhir_dunia.x / SAIZ_SEL)
	var min_y := floori(asal_dunia.y / SAIZ_SEL)
	var max_y := floori(akhir_dunia.y / SAIZ_SEL)
	var saiz_layar: float = SAIZ_SEL * skala
	for cx in range(min_x, max_x + 1):
		for cy in range(min_y, max_y + 1):
			var sel := Vector2i(cx, cy)
			if not _dilalui.has(sel):
				continue
			var pusat := Vector2((float(cx) + 0.5) * SAIZ_SEL,
				(float(cy) + 0.5) * SAIZ_SEL)
			var layar := tengah + (pusat - pos) * skala
			var saiz := Vector2(saiz_layar, saiz_layar)
			_kanvas.draw_rect(Rect2(layar - saiz * 0.5, saiz),
				Color(0.20, 0.55, 0.65, 0.95))
	# Part C: outline objek (cache), kon pandang dan penanda pemain.
	_lukis_objek(pos, tengah, skala, w, h)
	_kanvas.draw_arc(tengah, RADIUS_SCAN * skala, 0.0, TAU, 48,
		Color(WARNA_AKSEN, 0.40), 1.0)
	var arah: Vector2 = arah_pandang_pemain()
	if arah.length_squared() < 0.0001:
		arah = Vector2.UP
	_arah_pandang = arah.normalized()
	_lukis_kon_pandang(tengah, _arah_pandang)
	_lukis_penanda_pemain(tengah, _arah_pandang)
	# Sempadan map berwarna kuning.
	_kanvas.draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), WARNA_SEMPADAN, false, 2.0)
	_pos_lukis = pos
	_arah_lukis = _arah_pandang
