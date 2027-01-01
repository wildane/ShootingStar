extends Node2D

## Ujian headless Broken Wall Console TheAquaHusk:
## - Tiga spawner section (BrokenWallConsoleSpawner1/2/3), spawner_id unik,
##   masing-masing 3-5 konsol aktif daripada titik dinding section sendiri.
## - Art broken_console_top.webp top-view nipis (640x240, paparan 16x6 px) dengan
##   latar lut sinar; shader gelap/kabur -> terang + Glow kecil 26x10 hanya
##   bila disuluh.
## - Konsol duduk rata pada muka dinding: titik pada tepi poligon dinding,
##   rotasi menghadap masuk dinding, Sprite2D beralih (0,-3) ke dinding dan
##   z_index 5 (di bawah player 10, di atas lantai 0).
## - Badan pejal StaticBody2D (16x6, layer/mask sama dinding TheAquaHusk)
##   duduk dalam ruang dinding supaya player tak boleh lintas/tembus konsol
##   tanpa menyekat ruang, bucu atau peluru.
## - Konsol terang dan boleh di-harvest bila dalam kon Flashlight/lampu Gun
##   ATAU bulatan cahaya kecil keliling pemain (jejari sebenar lampu_bulat
##   128/2 x 0.55 = 35.2 px) yang menyala; SP dan server MP kongsi peraturan.
## - Konsol yang disekat kegelapan tunjuk popup merah gelap
##   "Can't harvest in the dark"; dua tangan penuh tunjuk popup
##   "Needs one free hand" (had 700 ms).
## - Syarat sekurang-kurangnya satu tangan kosong (Flashlight di tangan lain
##   dibenarkan), pemain dalam kapal/mati tidak boleh harvest.
## - Dalam kawasan gelap TheAquaHusk, konsol boleh di-harvest bila disuluh
##   Flashlight atau lampu Gun + satu tangan kosong (SP & MP); selain itu disekat.
## - Ketukan macam meteor: 5 ketukan, 1 item setiap ketukan (jumlah 5),
##   ketukan pertama serta-merta kemudian setiap 1 saat; animasi percikan api
##   + SFX scrap/logam + chime dapat_item; konsol habis selepas 5 ketukan.
## - Jadual drop konsol: Cable 50%, Fuse 20%, Battery 20%,
##   Electronic Component 10%.
## - Server MP guna logik ketukan DropComponent yang sama: 1 drop setiap
##   ketukan, maks 5 + kesan konsol_harvest.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const DropRef := preload("res://scene/Mob/DropComponent.gd")
const InventoriSusunRef := preload("res://scene/Inventory/InventoriSusun.gd")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
const SPAWNER_KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsoleSpawner.gd")
const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const SLOT_UJI := "uji_konsol_baharu"
const FAIL_INVENTORI := "user://pemain_inventori.json"
const POS_AREA := Vector2(-312.0, -992.0)
const POS_KONSOL_LOKAL := Vector2(136.0, 150.0)
const ID_FLASHLIGHT := "item_0047"
const ID_GUN := "item_0043"
const ID_KAPAK := "item_0044"


class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK


class KesihatanMatiPalsu extends Node:
	var is_dead: bool = true


var lulus: bool = true
var _simpan_inv: Array = []
var _kaunter_spawner_uji: int = 0


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	var inv = get_node_or_null("/root/InventoryManager")
	if inv != null:
		_simpan_inv = inv.senarai_barang.duplicate(true)
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _ada_popup_teks(teks: String) -> bool:
	var akar := get_tree().current_scene
	if akar == null:
		akar = self
	for n in akar.find_children("*", "Label", true, false):
		if n is Label and str((n as Label).text) == teks:
			return true
	return false


func _set_inv(senarai: Array) -> void:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return
	inv.set("_memulihkan", true)
	inv.set("senarai_barang", senarai.duplicate(true))
	inv.set("_memulihkan", false)
	if inv.has_signal("inventory_dikemaskini"):
		inv.emit_signal("inventory_dikemaskini")


func _jumlah_semua() -> int:
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return 0
	var n: int = 0
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY:
			n += int(e.get("kuantiti", 0))
	return n


func _id_dalam_inv() -> Array:
	var hasil: Array = []
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		return hasil
	for e in inv.senarai_barang:
		if typeof(e) == TYPE_DICTIONARY:
			hasil.append(str(e.get("id", "")))
	return hasil


func _buat_pemain() -> Node2D:
	var pemain := Node2D.new()
	pemain.name = "PemainKonsol"
	pemain.add_to_group("Player")
	pemain.set_meta("local", true)
	var sprite := Node2D.new()
	sprite.name = "SpriteBase"
	pemain.add_child(sprite)
	var kamera := Camera2D.new()
	kamera.name = "Camera2D"
	kamera.zoom = Vector2(0.4, 0.4)
	pemain.add_child(kamera)
	add_child(pemain)
	kamera.make_current()
	return pemain


func _id_daripada_scene(sc: PackedScene) -> String:
	if sc == null:
		return ""
	var item = sc.instantiate()
	if item == null:
		return ""
	var id := str(item.get("id_barang"))
	item.free()
	return id


func _material(konsol: Node) -> ShaderMaterial:
	var spr := konsol.get_node_or_null("Sprite2D") as Sprite2D
	if spr == null:
		return null
	return spr.material as ShaderMaterial


func _titik_spawner(sp: Node) -> Array:
	var hasil: Array = []
	if sp == null:
		return hasil
	for anak in sp.get_children():
		if anak is Marker2D:
			hasil.append(anak)
	return hasil


func _senarai_spawner_konsol(luas: Node) -> Array:
	var hasil: Array = []
	if luas == null:
		return hasil
	for anak in luas.get_children():
		if anak is Node2D and anak.is_in_group("BrokenWallConsoleSpawner"):
			hasil.append(anak)
	return hasil


func _konsol_aktif(luas: Node) -> Array:
	if luas == null:
		return []
	if luas.has_method("senarai_konsol_aktif"):
		return luas.call("senarai_konsol_aktif")
	var hasil: Array = []
	for sp in _senarai_spawner_konsol(luas):
		if sp.has_method("senarai_konsol_aktif"):
			hasil.append_array(sp.call("senarai_konsol_aktif"))
	return hasil


## Arah dari konsol ke ruang (bertentangan dinding), ikut rotasi konsol.
## local +Y konsol menghadap ruang; local -Y masuk dinding.
func _arah_ruang(konsol: Node2D) -> Vector2:
	return Vector2(0.0, 1.0).rotated(konsol.global_rotation)


func _jarak_tepi_poligon(poly: PackedVector2Array, p: Vector2) -> float:
	var best: float = INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var ab: Vector2 = b - a
		var l2: float = ab.length_squared()
		if l2 <= 0.0001:
			continue
		var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


## Benar bila badan pejal konsol 16x6 di (0,-3) duduk sepenuhnya dalam ruang
## dinding pejal (poligon dinding), jadi ia tak menambah penghalang ke ruang,
## tak menyangkut bucu player dan tak menyekat peluru/aksi lain.
func _badan_pejal_ok(luas: Node, konsol: Node2D, poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	var badan := konsol.get_node_or_null("BadanPejal") as StaticBody2D
	if badan == null or not badan.position.is_equal_approx(Vector2(0.0, -3.0)):
		return false
	var cs := badan.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null or not (cs.shape is RectangleShape2D):
		return false
	var segi := cs.shape as RectangleShape2D
	if not segi.size.is_equal_approx(Vector2(16.0, 6.0)):
		return false
	if not cs.position.is_equal_approx(Vector2.ZERO):
		return false
	# Semua sudut segi empat 16x6 (dalam ruang tempatan badan; dikecilkan 0.2 px)
	# mesti jatuh dalam poligon dinding pejal.
	for sudut in [Vector2(-7.8, -2.8), Vector2(7.8, -2.8), Vector2(7.8, 2.8), Vector2(-7.8, 2.8)]:
		var dunia: Vector2 = badan.to_global(sudut)
		if not Geometry2D.is_point_in_polygon(luas.to_local(dunia), poly):
			return false
	return true


## Benar bila titik marker betul-betul di muka dinding: kurang 0.75 px dari
## tepi poligon dinding, arah local -Y masuk ke pejal dinding dan local +Y
## menghadap ruang kosong.
func _di_muka_dinding(luas: Node, marker: Node2D, poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	var p_lokal: Vector2 = luas.to_local(marker.global_position)
	if _jarak_tepi_poligon(poly, p_lokal) > 0.75:
		return false
	var masuk: Vector2 = Vector2(0.0, -1.0).rotated(marker.global_rotation)
	var dlm: Vector2 = luas.to_local(marker.global_position + masuk * 1.5) - p_lokal
	var luar: Vector2 = luas.to_local(marker.global_position - masuk * 1.5) - p_lokal
	return Geometry2D.is_point_in_polygon(p_lokal + dlm, poly) \
		and not Geometry2D.is_point_in_polygon(p_lokal + luar, poly)


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	var bingkai := 0
	# Pastikan sekurang-kurangnya beberapa bingkai supaya Timer sempat memproses
	# walaupun bingkai pertama ujian berat.
	while Time.get_ticks_msec() < akhir or bingkai < 4:
		await get_tree().process_frame
		bingkai += 1


func _buat_spawner_uji(titik_pos: Array, rotasi: Array, minv: int, maxv: int, respawn: float) -> Node2D:
	var sp := Node2D.new()
	_kaunter_spawner_uji += 1
	sp.name = "SpawnerKonsolUji%d" % _kaunter_spawner_uji
	sp.set_script(SPAWNER_KONSOL)
	sp.set("konsol_scene", KONSOL)
	sp.set("min_konsol", minv)
	sp.set("max_konsol", maxv)
	sp.set("respawn_time", respawn)
	var c := Node2D.new()
	c.name = "Container"
	sp.add_child(c)
	var t := Timer.new()
	t.name = "Timer"
	sp.add_child(t)
	for i in titik_pos.size():
		var m := Marker2D.new()
		m.name = "TitikSpawn_%d" % (i + 1)
		m.position = titik_pos[i]
		if i < rotasi.size():
			m.rotation = float(rotasi[i])
		sp.add_child(m)
	return sp


func _jalan() -> void:
	await get_tree().process_frame

	# ---- 1. Art, scene, DropComponent ----
	var tex := load("res://scene/Area/TheAquaHusk/broken_console_top.webp") as Texture2D
	var tex_img: Image = tex.get_image() if tex != null else null
	var lut_sinar: bool = tex_img != null and tex_img.detect_alpha() \
			and tex_img.get_pixel(0, 0).a < 0.05 and tex_img.get_pixel(639, 239).a < 0.05 \
			and tex_img.get_pixel(320, 120).a > 0.9
	var nisbah_panel: float = 0.0
	if tex != null and tex.get_size().y > 0.0:
		nisbah_panel = tex.get_size().x / tex.get_size().y
	_semak(tex != null and tex.get_size() == Vector2(640.0, 240.0) and lut_sinar \
			and nisbah_panel > 2.5,
		"K1: Art broken_console_top.webp top-view nipis 640x240 (nisbah 2.67) dengan latar lut sinar")
	var k0 := KONSOL.instantiate() as Area2D
	add_child(k0)
	await get_tree().process_frame
	var spr0 := k0.get_node_or_null("Sprite2D") as Sprite2D
	var mat0 := _material(k0)
	var saiz_spr0: Vector2 = spr0.texture.get_size() * spr0.scale if spr0 != null and spr0.texture != null else Vector2.ZERO
	var glow0 := k0.get_node_or_null("Glow") as ColorRect
	var mat_glow0 := glow0.material as ShaderMaterial if glow0 != null else null
	_semak(spr0 != null and spr0.texture == tex \
			and spr0.scale.is_equal_approx(Vector2(0.025, 0.025)) \
			and saiz_spr0.is_equal_approx(Vector2(16.0, 6.0)),
		"K2: Nod BrokenWallConsole scale 0.025 pada tekstur 640x240 = saiz 16x6 px (lebih kecil daripada player)")
	_semak(glow0 != null and mat_glow0 != null \
			and not glow0.visible and float(mat_glow0.get_shader_parameter("keamatan")) < 0.05,
		"K2b: Lapisan Glow cyan ada tetapi tersembunyi dalam keadaan gelap")
	_semak(int(k0.get("id_lapisan_kawasan")) == 1,
		"K2e: Konsol berada pada lapisan floor bawah TheAquaHusk (ID 1)")
	var rapat_dinding_sah: bool = spr0 != null \
			and spr0.position.is_equal_approx(Vector2(0.0, -3.0)) \
			and glow0 != null and glow0.size.is_equal_approx(Vector2(26.0, 10.0)) \
			and (glow0.position + glow0.size * 0.5).is_equal_approx(Vector2(0.0, -3.0)) \
			and k0.z_index == 5
	_semak(rapat_dinding_sah,
		"K2c: Sprite2D beralih (0,-3) rata pada muka dinding, Glow kecil 26x10 sepusat panel, z_index 5 di bawah player 10")
	var badan0 := k0.get_node_or_null("BadanPejal") as StaticBody2D
	var cs_badan0 := badan0.get_node_or_null("CollisionShape2D") as CollisionShape2D if badan0 != null else null
	var segi_badan0 := cs_badan0.shape as RectangleShape2D if cs_badan0 != null else null
	_semak(badan0 != null and badan0.collision_layer == 32 and badan0.collision_mask == 65665 \
			and badan0.position.is_equal_approx(Vector2(0.0, -3.0)) \
			and segi_badan0 != null and segi_badan0.size.is_equal_approx(Vector2(16.0, 6.0)) \
			and is_equal_approx(float(k0.get("jarak_harvest")), 8.0),
		"K2d: Badan pejal StaticBody2D 16x6 di (0,-3), layer 2 / mask 65665 sama macam dinding, jarak_harvest 8 (margin BentukLombong)")
	var drop0 := k0.get_node_or_null("DropComponent")
	var senarai0: Array = drop0.get("drop_scenes") if drop0 != null else []
	var pct0: Array = drop0.get("drop_percentages") if drop0 != null else []
	var jumlah_pct: float = 0.0
	for v in pct0:
		jumlah_pct += float(v)
	_semak(drop0 != null and senarai0.size() == 4 and pct0.size() == senarai0.size() \
			and absf(jumlah_pct - 100.0) < 0.01,
		"K3: Konsol ada DropComponent dengan 4 drop_scenes + drop_percentages sepadan")
	var id_jadual: Array = []
	var nama_jadual: Array = []
	var ikon_256: bool = true
	var data_4_sah: bool = true
	var stack_4_sah: bool = true
	for sc in senarai0:
		var item0 = sc.instantiate()
		if item0 == null:
			continue
		var id_x := str(item0.get("id_barang"))
		var nama_x := str(item0.get("nama_barang"))
		var ikon_x = item0.get("ikon_barang")
		id_jadual.append(id_x)
		nama_jadual.append(nama_x)
		if not (ikon_x is Texture2D) or (ikon_x as Texture2D).get_size() != Vector2(256.0, 256.0):
			ikon_256 = false
		item0.free()
		var dd := DropRef.data_drop_scene(sc)
		if str(dd.get("id", "")) != id_x or str(dd.get("nama", "")) != nama_x \
				or not ResourceLoader.exists(str(dd.get("ikon_path", ""))) \
				or not ResourceLoader.exists(str(dd.get("scene_path", ""))):
			data_4_sah = false
		if InventoriSusunRef.kategori_item(id_x) != "Refined" or not InventoriSusunRef.boleh_stack(id_x):
			stack_4_sah = false
	var jadual_tepat: bool = senarai0.size() == 4 \
			and str(id_jadual[0]) == "item_0049" and str(id_jadual[1]) == "item_0050" \
			and str(id_jadual[2]) == "item_0051" and str(id_jadual[3]) == "item_0048" \
			and str(nama_jadual[0]) == "Cable" and str(nama_jadual[1]) == "Fuse" \
			and str(nama_jadual[2]) == "Battery" and str(nama_jadual[3]) == "Electronic Component" \
			and pct0.size() == 4 and is_equal_approx(float(pct0[0]), 50.0) \
			and is_equal_approx(float(pct0[1]), 20.0) \
			and is_equal_approx(float(pct0[2]), 20.0) \
			and is_equal_approx(float(pct0[3]), 10.0)
	_semak(jadual_tepat,
		"K3b: Jadual drop konsol = Cable 50%, Fuse 20%, Battery 20%, Electronic Component 10% (Steel/Iron/Silica/Cosmic Scale dibuang)")
	_semak(ikon_256 and data_4_sah and stack_4_sah,
		"K3c: Empat item ada nama tepat, ikon 256x256, data_drop_scene lengkap, Refined dan boleh stack")
	_semak(k0.get("sela_harvest") != null and is_equal_approx(float(k0.get("sela_harvest")), 1.0) \
			and int(k0.get("jumlah_roll_drop")) == 1 and int(k0.get("baki_ketukan")) == 5 \
			and int(k0.get("hp")) == 10 and int(k0.get("hp_maks")) == 10 \
			and not bool(k0.get("habis")),
		"K3d: Konsol mula dengan 5 ketukan (HP 10), sela ketukan 1 saat, satu roll 1 item")
	_semak(mat0 != null and str(mat0.get_shader_parameter("kabur")) != "<null>" \
			and float(mat0.get_shader_parameter("kabur")) > 0.9 \
			and float(mat0.get_shader_parameter("kecerahan")) < 1.0,
		"K4: Shader konsol mula dalam keadaan gelap + kabur")
	k0.queue_free()
	await get_tree().process_frame

	# ---- 2. Logik roll DropComponent yang sama ----
	var sc_awal: PackedScene = DropRef.gulung_scene(senarai0, pct0, 0.0)
	var sc_akhir: PackedScene = DropRef.gulung_scene(senarai0, pct0, 0.999)
	var data_awal: Dictionary = DropRef.data_drop_scene(sc_awal)
	var data_akhir: Dictionary = DropRef.data_drop_scene(sc_akhir)
	_semak(sc_awal != null and sc_akhir != null and sc_awal != sc_akhir \
			and str(data_awal.get("id", "")) != "" and str(data_akhir.get("id", "")) != "" \
			and str(data_awal.get("nama", "")) != "" \
			and str(data_awal.get("scene_path", "")) == sc_awal.resource_path,
		"K5: gulung_scene pilih ikut berat (0.0 Cable, 0.999 Electronic Component); data_drop_scene lengkap")
	var peta_roll: Array = [[0.25, "item_0049", "Cable"], [0.55, "item_0050", "Fuse"], [0.75, "item_0051", "Battery"], [0.95, "item_0048", "Electronic Component"]]
	var peta_sah: bool = true
	for p in peta_roll:
		var sc_p = DropRef.gulung_scene(senarai0, pct0, float(p[0]))
		var dd_p: Dictionary = DropRef.data_drop_scene(sc_p)
		if sc_p == null or str(dd_p.get("id", "")) != str(p[1]) or str(dd_p.get("nama", "")) != str(p[2]):
			peta_sah = false
	_semak(peta_sah, "K5b: Peta roll Cable 50%, Fuse 20%, Battery 20%, Electronic Component 10% betul")

	# ---- 3. Syarat tangan kosong (SP) ----
	var p := _buat_pemain()
	EquipRef.set_slot_items(p, {})
	_semak(EquipRef.tangan_kosong(p) and EquipRef.ada_tangan_kosong(p),
		"K6: Dua-dua tangan kosong sah untuk harvest")
	EquipRef.set_slot_items(p, {"right_hand": ID_FLASHLIGHT})
	_semak(EquipRef.tangan_kosong(p),
		"K7: Tangan kiri kosong + kanan pegang Flashlight sah")
	EquipRef.set_slot_items(p, {"left_hand": ID_FLASHLIGHT})
	_semak(EquipRef.tangan_kosong(p),
		"K8: Tangan kanan kosong + kiri pegang Flashlight sah")
	EquipRef.set_slot_items(p, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK})
	_semak(not EquipRef.tangan_kosong(p),
		"K9: Kedua-dua tangan berisi (Flashlight + Pickaxe) ditolak")
	EquipRef.set_slot_items(p, {"left_hand": ID_KAPAK, "right_hand": ID_FLASHLIGHT})
	_semak(not EquipRef.tangan_kosong(p),
		"K10: Kedua-dua tangan berisi (Pickaxe + Flashlight) ditolak")
	p.add_to_group("DalamKapal")
	EquipRef.set_slot_items(p, {})
	_semak(not EquipRef.tangan_kosong(p),
		"K11: Pemain dalam kapal tidak boleh harvest walaupun tangan kosong")
	p.remove_from_group("DalamKapal")
	var hc := KesihatanMatiPalsu.new()
	hc.name = "HealthComponent"
	p.add_child(hc)
	_semak(not EquipRef.tangan_kosong(p),
		"K12: Pemain mati tidak boleh harvest walaupun tangan kosong")
	hc.queue_free()
	p.queue_free()
	await get_tree().process_frame

	# ---- 4. Gelap/kabur -> terang bila disuluh Flashlight ----
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	luas.set_process(false)
	var sp_k_list := _senarai_spawner_konsol(luas)
	var aktif_k := _konsol_aktif(luas)
	var ada_mendatar := false
	var ada_menegak := false
	var sp_id_unik := {}
	var sp_k_sah: bool = sp_k_list.size() == 3
	for sp in sp_k_list:
		if sp.get_script() != SPAWNER_KONSOL \
				or sp.get_node_or_null("Container") == null \
				or sp.get_node_or_null("Timer") == null:
			sp_k_sah = false
		var sid := str(sp.get("spawner_id"))
		if sid == "" or sp_id_unik.has(sid):
			sp_k_sah = false
		sp_id_unik[sid] = true
		var tk := _titik_spawner(sp)
		if tk.size() < 5:
			sp_k_sah = false
		for mk in tk:
			if is_equal_approx(absf((mk as Node2D).rotation), 0.0):
				ada_mendatar = true
			elif is_equal_approx(absf((mk as Node2D).rotation), PI * 0.5):
				ada_menegak = true
		if int(sp.get("min_konsol")) != 3 or int(sp.get("max_konsol")) != 5 \
				or float(sp.get("respawn_time")) <= 0.0:
			sp_k_sah = false
	_semak(sp_k_sah and ada_mendatar and ada_menegak,
		"K13a: Tiga spawner konsol dengan spawner_id unik, titik dinding (mendatar 0°, menegak 90°), min 3, max 5, respawn_time dan Timer")
	var aktif_sah: bool = false
	var jumlah_target: int = 0
	if sp_k_list.size() == 3:
		aktif_sah = true
		for sp in sp_k_list:
			var akt_sp: Array = sp.call("senarai_konsol_aktif")
			var tc := int(sp.get("target_count"))
			jumlah_target += tc
			if tc < 3 or tc > 5 or akt_sp.size() != tc:
				aktif_sah = false
		if aktif_k.size() != jumlah_target:
			aktif_sah = false
	var indeks_unik := {}
	var setiap_titik_sah := true
	var semua_dalam_kawasan := true
	var saiz_rot_sah := true
	var dinding_sah := true
	var badan_sah := true
	var id_konsol_unik := {}
	var dinding_fizik := luas.get_node_or_null("StaticBody2D2") as StaticBody2D
	if dinding_fizik == null:
		badan_sah = false
	var pol_node_k := luas.get_node_or_null("StaticBody2D2/CollisionPolygon2D") as CollisionPolygon2D
	var pol_wall := PackedVector2Array()
	if pol_node_k != null:
		pol_wall = pol_node_k.polygon
	if pol_wall.size() < 3:
		dinding_sah = false
	for k in aktif_k:
		if not (k is Node2D) or not is_instance_valid(k):
			setiap_titik_sah = false
			continue
		var id_k := int((k as Node).get("id_konsol"))
		if id_k <= 0 or id_konsol_unik.has(id_k):
			setiap_titik_sah = false
		id_konsol_unik[id_k] = true
		var ibu_k := (k as Node).get_parent()
		var sp_induk: Node = ibu_k.get_parent() if ibu_k != null else null
		if sp_induk == null or not sp_k_list.has(sp_induk):
			setiap_titik_sah = false
			continue
		var tk_induk := _titik_spawner(sp_induk)
		var idx := int((k as Node).get_meta("titik_spawn", -1))
		var kunci := "%s:%d" % [str(sp_induk.name), idx]
		if idx < 0 or idx >= tk_induk.size() or indeks_unik.has(kunci):
			setiap_titik_sah = false
		else:
			indeks_unik[kunci] = true
			var marker := tk_induk[idx] as Marker2D
			if (k as Node2D).global_position.distance_to(marker.global_position) > 0.1:
				setiap_titik_sah = false
			if absf(angle_difference((k as Node2D).global_rotation, marker.global_rotation)) > 0.001:
				saiz_rot_sah = false
			if not _di_muka_dinding(luas, marker, pol_wall):
				dinding_sah = false
		var spr_k := (k as Node).get_node_or_null("Sprite2D") as Sprite2D
		if spr_k == null or not spr_k.scale.is_equal_approx(Vector2(0.025, 0.025)) \
				or not (spr_k.texture.get_size() * spr_k.scale).is_equal_approx(Vector2(16.0, 6.0)) \
				or not spr_k.position.is_equal_approx(Vector2(0.0, -3.0)):
			saiz_rot_sah = false
		if not bool(luas.call("dalam_kawasan", (k as Node2D).global_position)):
			semua_dalam_kawasan = false
		var badan_k := (k as Node).get_node_or_null("BadanPejal") as StaticBody2D
		if badan_k == null or dinding_fizik == null \
				or badan_k.collision_layer != dinding_fizik.collision_layer \
				or badan_k.collision_mask != dinding_fizik.collision_mask \
				or not _badan_pejal_ok(luas, k as Node2D, pol_wall):
			badan_sah = false
	_semak(aktif_sah and setiap_titik_sah and saiz_rot_sah,
		"K13b: Setiap spawner 3-5 konsol aktif rawak pada titik sendiri, id_konsol unik, saiz 16x6, rotasi ikut dinding")
	_semak(dinding_sah,
		"K13d: Semua konsol aktif duduk di muka dinding (titik pada tepi poligon dinding, arah masuk dinding, Sprite2D offset -3 px ke dinding)")
	_semak(badan_sah,
		"K13e: Badan pejal konsol layer/mask sama dinding TheAquaHusk dan bentuk 16x6 duduk dalam ruang dinding (tak sekat ruang/bucu/peluru)")
	_semak(semua_dalam_kawasan,
		"K13c: Semua konsol spawn dalam kawasan gelap TheAquaHusk")
	var konsol := aktif_k[0] as Area2D if not aktif_k.is_empty() else null
	_semak(konsol != null,
		"K13: BrokenWallConsole aktif wujud dalam kawasan gelap TheAquaHusk")
	if konsol != null:
		konsol.set_process(false)
		konsol.call("_kemas_kini_cahaya")
	var bahan := _material(konsol) if konsol != null else null
	var glow_k := konsol.get_node_or_null("Glow") as ColorRect if konsol != null else null
	var mat_glow_k := glow_k.material as ShaderMaterial if glow_k != null else null
	_semak(bahan != null and not bool(konsol.get("disuluh")) \
			and float(bahan.get_shader_parameter("kabur")) > 0.9 \
			and float(bahan.get_shader_parameter("kecerahan")) <= 0.9 \
			and glow_k != null and not glow_k.visible \
			and mat_glow_k != null and float(mat_glow_k.get_shader_parameter("keamatan")) < 0.05,
		"K14: Tanpa suluhan konsol kekal gelap + kabur, Glow cyan padam")
	var p_fl := _buat_pemain()
	var arah_ruang_k: Vector2 = _arah_ruang(konsol) if konsol != null else Vector2.RIGHT
	p_fl.global_position = konsol.global_position + arah_ruang_k * 30.0 if konsol != null else Vector2.ZERO
	var spr_base := p_fl.get_node("SpriteBase") as Node2D
	spr_base.rotation = (-arah_ruang_k).angle() - PI * 0.5 # hadap ke konsol dari ruang
	EquipRef.set_slot(p_fl, "right_hand", ID_FLASHLIGHT, EquipRef.data_lalai(ID_FLASHLIGHT))
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var kena_suluh: bool = bool(luas.call("disuluh_untuk_tembakan", konsol.global_position, "")) \
		if konsol != null else false
	if konsol != null:
		konsol.call("_kemas_kini_cahaya")
	_semak(kena_suluh and konsol != null and bool(konsol.get("disuluh")) \
			and bahan != null and float(bahan.get_shader_parameter("kabur")) < 0.05 \
			and float(bahan.get_shader_parameter("kecerahan")) > 1.0 \
			and glow_k != null and glow_k.visible \
			and mat_glow_k != null and float(mat_glow_k.get_shader_parameter("keamatan")) > 0.9 \
			and glow_k.size.is_equal_approx(Vector2(26.0, 10.0)),
			"K15: Disuluh kon Flashlight -> konsol terang + tajam (kabur 0) dan Glow kecil cyan menyala (26x10)")
	# Keluar cahaya: pusing belakang -> gelap semula.
	EquipRef.set_slot(p_fl, "right_hand", "", {})
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	if konsol != null:
		konsol.call("_kemas_kini_cahaya")
	_semak(konsol != null and not bool(konsol.get("disuluh")) \
			and float(bahan.get_shader_parameter("kabur")) > 0.9 \
			and glow_k != null and not glow_k.visible \
			and mat_glow_k != null and float(mat_glow_k.get_shader_parameter("keamatan")) < 0.05,
		"K16: Flashlight ditanggalkan -> konsol gelap + kabur semula dan Glow padam")
	# Bulatan cahaya kecil keliling pemain (SP): jarak sebenar lampu_bulat
	# 128/2 x 0.55 = 35.2 px; aktif hanya bila lampu menyala, bukan kon sahaja.
	var konsol_b := KONSOL.instantiate() as Area2D
	luas.add_child(konsol_b)
	konsol_b.set_process(false)
	konsol_b.global_position = luas.to_global(Vector2(300.0, 200.0))
	await get_tree().process_frame
	var radius_b: float = float(luas.call("jejari_bulatan"))
	var glow_b := konsol_b.get_node_or_null("Glow") as ColorRect
	EquipRef.set_slot(p_fl, "right_hand", ID_FLASHLIGHT, EquipRef.data_lalai(ID_FLASHLIGHT))
	p_fl.global_position = konsol_b.global_position + Vector2(0.0, -18.0)
	spr_base.rotation = PI # hadap atas, membelakangi konsol di bawah
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var dalam_bulatan: bool = bool(luas.call("disuluh_bulatan", konsol_b.global_position))
	var luar_kon: bool = not bool(luas.call("disuluh_flashlight", konsol_b.global_position))
	konsol_b.call("_kemas_kini_cahaya")
	_semak(is_equal_approx(radius_b, 35.2) and dalam_bulatan and luar_kon \
			and bool(luas.call("disuluh_konsol", konsol_b.global_position)) \
			and bool(konsol_b.get("disuluh")) \
			and glow_b != null and glow_b.visible,
		"K16b: Bulatan cahaya kecil (jejari 35.2 px) terangkan konsol di luar kon bila lampu menyala")
	var harvest_bulatan: bool = bool(konsol_b.call("harvest", p_fl))
	_semak(harvest_bulatan and int(konsol_b.get("baki_ketukan")) == 4,
		"K16c: Harvest konsol dibenarkan melalui bulatan cahaya kecil + satu tangan kosong (baki 5->4)")
	# Di luar bulatan (40 px), di luar kon dan di luar jidar sentuh: disekat tanpa popup.
	p_fl.global_position = konsol_b.global_position + Vector2(0.0, -40.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	p_fl.remove_meta("suluhan_tolak_masa")
	konsol_b.call("_kemas_kini_cahaya")
	var di_luar_semua: bool = not bool(luas.call("disuluh_konsol", konsol_b.global_position)) \
			and not bool(konsol_b.get("disuluh"))
	var baki_luar_b := int(konsol_b.get("baki_ketukan"))
	var harvest_luar: bool = bool(konsol_b.call("harvest", p_fl))
	konsol_b.call("_kemas_kini_pemain_harvest", 0.0)
	_semak(di_luar_semua and not harvest_luar \
			and int(konsol_b.get("baki_ketukan")) == baki_luar_b \
			and not p_fl.has_meta("suluhan_tolak_masa"),
		"K16d: Luar kon, luar bulatan dan luar jidar sentuh (40 px) -> konsol gelap + disekat tanpa popup")
	# Lampu habis (durability 0): bulatan tak dikira, konsol kekal gelap.
	var data_fl_mati: Dictionary = EquipRef.data_lalai(ID_FLASHLIGHT)
	data_fl_mati["durability"] = 0
	EquipRef.set_slot(p_fl, "right_hand", ID_FLASHLIGHT, data_fl_mati)
	p_fl.global_position = konsol_b.global_position + Vector2(0.0, -18.0)
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	p_fl.remove_meta("suluhan_tolak_masa")
	_semak(not bool(luas.call("disuluh_bulatan", konsol_b.global_position)) \
			and not bool(konsol_b.call("harvest", p_fl)) \
			and p_fl.has_meta("suluhan_tolak_masa") \
			and _ada_popup_teks("Can't harvest in the dark"),
		"K16e: Lampu habis (durability 0) -> bulatan tak dikira, konsol disekat + popup merah gelap")
	# Lampu Gun berlampu (mana-mana tangan): bulatan aktif; Gun tanpa lampu tak aktif.
	EquipRef.set_slot_items(p_fl, {"right_hand": ID_GUN},
		{"right_hand": {"id": ID_GUN, "durability": 100, "lamp": true}})
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var bulatan_gun: bool = bool(luas.call("disuluh_bulatan", konsol_b.global_position))
	EquipRef.set_slot_items(p_fl, {"right_hand": ID_GUN},
		{"right_hand": {"id": ID_GUN, "durability": 100}})
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var bulatan_gun_tanpa: bool = bool(luas.call("disuluh_bulatan", konsol_b.global_position))
	_semak(bulatan_gun and not bulatan_gun_tanpa,
		"K16f: Bulatan cahaya aktif dengan lampu Gun berlampu dan padam bila Gun tanpa lampu")
	konsol_b.queue_free()
	p_fl.queue_free()
	luas.queue_free()
	await get_tree().process_frame

	# ---- 5. Ketukan SP: syarat tangan, 5 ketukan/5 item, animasi, SFX ----
	_set_inv([])
	var pk := _buat_pemain()
	var konsol2 := KONSOL.instantiate() as Area2D
	konsol2.position = Vector2(500.0, 500.0)
	add_child(konsol2)
	await get_tree().process_frame
	konsol2.set_process(false)
	pk.global_position = konsol2.global_position + Vector2(20.0, 0.0)
	var id_dibenarkan: Array = []
	for sc in senarai0:
		id_dibenarkan.append(_id_daripada_scene(sc))
	var audio_awal: int = int(Sfx.metrik_audio().get("diputar", 0))
	EquipRef.set_slot_items(pk, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK})
	pk.remove_meta("suluhan_tolak_masa")
	var berjaya_penuh: bool = bool(konsol2.call("harvest", pk))
	_semak(not berjaya_penuh and _jumlah_semua() == 0 and int(konsol2.get("jumlah_harvest")) == 0 \
			and int(konsol2.get("baki_ketukan")) == 5 \
			and pk.has_meta("suluhan_tolak_masa") \
			and _ada_popup_teks("Needs one free hand"),
		"K17: SP tolak ketukan bila kedua-dua tangan berisi + popup Needs one free hand (baki kekal 5)")
	EquipRef.set_slot_items(pk, {"right_hand": ID_FLASHLIGHT})
	var berjaya_1: bool = bool(konsol2.call("harvest", pk))
	var id_1 := _id_dalam_inv()
	var semua_sah: bool = id_1.size() >= 1
	for id_x in id_1:
		if not id_dibenarkan.has(id_x):
			semua_sah = false
	var percikan := konsol2.get_node_or_null("PercikanApi")
	var audio_lepas1: int = int(Sfx.metrik_audio().get("diputar", 0))
	var ikon_sp_sah: bool = true
	var nama_sp_sah: bool = true
	var inv_sp = get_node_or_null("/root/InventoryManager")
	if inv_sp != null:
		for e in inv_sp.senarai_barang:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var ikon_e = e.get("ikon", null)
			if not (ikon_e is Texture2D) or not ResourceLoader.exists((ikon_e as Texture2D).resource_path):
				ikon_sp_sah = false
			var nama_e := str(e.get("nama", ""))
			if nama_e != "Electronic Component" and nama_e != "Cable" \
					and nama_e != "Fuse" and nama_e != "Battery":
				nama_sp_sah = false
	_semak(berjaya_1 and _jumlah_semua() == 1 and semua_sah and ikon_sp_sah and nama_sp_sah \
			and int(konsol2.get("baki_ketukan")) == 4 and int(konsol2.get("hp")) == 8,
		"K18: Ketukan pertama bagi tepat 1 item DropComponent (baki 4, HP 8) dengan id, nama dan ikon betul")
	_semak(bool(konsol2.get("animasi_aktif")) and percikan != null and percikan is CPUParticles2D \
			and int(konsol2.get("jumlah_harvest")) == 1 and int(konsol2.get("jumlah_ketukan")) == 1,
		"K19: Ketukan main animasi pergangan/percikan api dan kira 1 item")
	_semak(Sfx._aliran.has("retak") and Sfx._aliran.has("dapat_item") \
			and audio_lepas1 - audio_awal >= 2,
		"K20: Ketukan main SFX scrap logam/elektrik dan chime dapat_item")
	# Dua-dua tangan kosong: habiskan baki 4 ketukan -> jumlah 5 item.
	EquipRef.set_slot_items(pk, {})
	var semua_ketuk_ok: bool = true
	for i in 4:
		var sebelum: int = _jumlah_semua()
		var ok_x: bool = bool(konsol2.call("harvest", pk))
		if not ok_x or _jumlah_semua() != sebelum + 1:
			semua_ketuk_ok = false
	_semak(semua_ketuk_ok and _jumlah_semua() == 5 and int(konsol2.get("jumlah_harvest")) == 5 \
			and int(konsol2.get("baki_ketukan")) == 0 and int(konsol2.get("hp")) == 0 \
			and bool(konsol2.get("habis")),
		"K21: 5 ketukan = 5 item (1 item setiap ketukan), konsol habis selepas ketukan ke-5")
	var berjaya_lebat: bool = bool(konsol2.call("harvest", pk))
	_semak(not berjaya_lebat and _jumlah_semua() == 5 and int(konsol2.get("jumlah_harvest")) == 5,
		"K21b: Ketukan ke-6 ditolak, konsol kekal 5 item")
	# Sentuhan berterusan macam meteor: pertama serta-merta, kemudian setiap ~1 saat.
	_set_inv([])
	var konsol_auto := KONSOL.instantiate() as Area2D
	konsol_auto.position = Vector2(900.0, 500.0)
	add_child(konsol_auto)
	await get_tree().process_frame
	konsol_auto.set_process(false)
	var pk_auto := _buat_pemain()
	pk_auto.global_position = konsol_auto.global_position + Vector2(20.0, 0.0)
	EquipRef.set_slot_items(pk_auto, {})
	konsol_auto.call("_kemas_kini_pemain_harvest", 0.0)
	var selepas_sentuh: int = _jumlah_semua()
	konsol_auto.call("_kemas_kini_pemain_harvest", 0.9)
	var selepas_belum_sela: int = _jumlah_semua()
	konsol_auto.call("_kemas_kini_pemain_harvest", 0.2)
	var selepas_sela: int = _jumlah_semua()
	for i in 3:
		konsol_auto.call("_kemas_kini_pemain_harvest", 1.0)
	var selepas_lima: int = _jumlah_semua()
	konsol_auto.call("_kemas_kini_pemain_harvest", 1.0)
	konsol_auto.call("_kemas_kini_pemain_harvest", 1.0)
	_semak(selepas_sentuh == 1 and selepas_belum_sela == 1 and selepas_sela == 2 \
			and selepas_lima == 5 and _jumlah_semua() == 5 \
			and bool(konsol_auto.get("habis")) and int(konsol_auto.get("baki_ketukan")) == 0,
		"K22: Sentuh berterusan ketuk serta-merta kemudian setiap 1 saat; berhenti selepas 5 item")
	# Helper server: satu roll = tepat 1 data drop, bukan 2.
	var drops_srv: Array = konsol2.call("gulung_drop_server")
	var drops_sah: bool = drops_srv.size() == 1
	for d in drops_srv:
		if typeof(d) != TYPE_DICTIONARY or not id_dibenarkan.has(str(d.get("id", ""))) \
				or str(d.get("nama", "")) == "" or str(d.get("scene_path", "")) == "" \
				or not ResourceLoader.exists(str(d.get("ikon_path", ""))):
			drops_sah = false
	_semak(drops_sah,
		"K23: gulung_drop_server pulangkan tepat 1 data drop DropComponent (satu roll)")
	# Jarak sentuh dekat: 25 px (dulu dalam 50 px) ditolak; 10 px diterima (SP).
	var konsol_j := KONSOL.instantiate() as Area2D
	konsol_j.position = Vector2(1700.0, 1700.0)
	add_child(konsol_j)
	await get_tree().process_frame
	konsol_j.set_process(false)
	var pk_j := _buat_pemain()
	EquipRef.set_slot_items(pk_j, {})
	pk_j.global_position = konsol_j.global_position + Vector2(25.0, 0.0)
	var jauh_dalam: bool = bool(konsol_j.call("dalam_jidar_harvest", pk_j.global_position))
	var jauh_harvest: bool = bool(konsol_j.call("harvest", pk_j))
	konsol_j.call("_kemas_kini_pemain_harvest", 0.0)
	var jauh_baki: int = int(konsol_j.get("baki_ketukan"))
	pk_j.global_position = konsol_j.global_position + Vector2(10.0, 0.0)
	var dekat_dalam: bool = bool(konsol_j.call("dalam_jidar_harvest", pk_j.global_position))
	var dekat_harvest: bool = bool(konsol_j.call("harvest", pk_j))
	var dekat_baki: int = int(konsol_j.get("baki_ketukan"))
	konsol_j.call("_kemas_kini_pemain_harvest", 0.0)
	var auto_baki: int = int(konsol_j.get("baki_ketukan"))
	_semak(not jauh_dalam and not jauh_harvest and jauh_baki == 5 \
			and dekat_dalam and dekat_harvest and dekat_baki == 4 and auto_baki == 3,
		"K24: SP tolak harvest konsol dari jauh (25 px) dan benarkan dekat (10 px) melalui semakan jarak badan pejal")
	pk_j.queue_free()
	konsol_j.queue_free()
	await get_tree().process_frame
	pk_auto.queue_free()
	konsol_auto.queue_free()
	pk.queue_free()
	konsol2.queue_free()
	await get_tree().process_frame

	# ---- 5b. Lapisan floor: konsol hanya boleh di-scrap pada ID 1 ----
	_set_inv([])
	var pk_lap := _buat_pemain()
	EquipRef.set_slot_items(pk_lap, {"right_hand": ID_FLASHLIGHT})
	var konsol_lap := KONSOL.instantiate() as Area2D
	konsol_lap.position = Vector2(500.0, 560.0)
	add_child(konsol_lap)
	await get_tree().process_frame
	konsol_lap.set_process(false)
	pk_lap.global_position = konsol_lap.global_position + Vector2(10.0, 0.0)
	pk_lap.set_meta("id_lapisan_kawasan", 0)
	var harvest_atas: bool = bool(konsol_lap.call("harvest", pk_lap))
	var baki_atas: int = int(konsol_lap.get("baki_ketukan"))
	var inv_atas: int = _jumlah_semua()
	pk_lap.set_meta("id_lapisan_kawasan", 1)
	pk_lap.remove_meta("suluhan_tolak_masa")
	var harvest_bawah: bool = bool(konsol_lap.call("harvest", pk_lap))
	_semak(not harvest_atas and baki_atas == 5 and inv_atas == 0 \
			and harvest_bawah and int(konsol_lap.get("baki_ketukan")) == 4 and _jumlah_semua() == 1,
		"K25: SP tolak harvest konsol dari lapisan bumbung ID 0; benarkan hanya pada lapisan floor ID 1 (baki 5->4)")
	pk_lap.queue_free()
	konsol_lap.queue_free()
	await get_tree().process_frame

	# ---- 6. Klien MP: sentuh/kesan/drop melalui MultiplayerWorld -------
	await _uji_klien_mp(senarai0, id_dibenarkan)
	await _uji_klien_mp_gelap()

	# ---- 7. Server MP: authoritatif, logik & drop sama ----
	await _uji_server_mp(senarai0, id_dibenarkan)

	# ---- 8. Item konsol dalam inventori SP: simpan dan muat semula ----
	await _uji_simpan_muat_baharu(senarai0, id_dibenarkan)

	# ---- 9. Spawner: undian 3-5 rawak dan respawn SP ----
	await _uji_spawner_respawn(senarai0)

	# ---- Bersihkan ----
	_set_inv(_simpan_inv)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	print("HASIL: " + ("LULUS" if lulus else "GAGAL"))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)


func _uji_klien_mp(senarai0: Array, id_dibenarkan: Array) -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.user_id = "1"
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	var pk := _buat_pemain()
	var konsol := KONSOL.instantiate() as Area2D
	konsol.position = Vector2(900.0, 500.0)
	add_child(konsol)
	await get_tree().process_frame
	konsol.set_process(false)
	pk.global_position = konsol.global_position + Vector2(20.0, 0.0)
	var sentuh: Dictionary = mw.get("_sentuh_konsol")
	EquipRef.set_slot_items(pk, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK})
	pk.remove_meta("suluhan_tolak_masa")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.is_empty() and pk.has_meta("suluhan_tolak_masa") \
			and _ada_popup_teks("Needs one free hand"),
		"C1: Klien MP tidak hantar konsol_harvest bila kedua-dua tangan berisi + popup Needs one free hand")
	EquipRef.set_slot_items(pk, {"right_hand": ID_FLASHLIGHT})
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2: Klien MP hantar konsol_harvest bila tangan kosong + Flashlight dan menyentuh konsol")
	# Jauh 25 px (dulu dalam 50 px) tetapi dekat lampu: tidak hantar.
	sentuh.clear()
	pk.global_position = konsol.global_position + Vector2(25.0, 0.0)
	mw.call("_kemas_kini_harvest_konsol")
	_semak(not sentuh.has(1),
		"C2j: Klien MP tolak konsol_harvest bila jauh (25 px > jidar sentuh dekat)")
	# Klien di lapisan bumbung ID 0 tidak hantar walaupun dekat & tangan kosong.
	pk.global_position = konsol.global_position + Vector2(10.0, 0.0)
	sentuh.clear()
	pk.set_meta("id_lapisan_kawasan", 0)
	mw.call("_kemas_kini_harvest_konsol")
	_semak(not sentuh.has(1),
		"C2k: Klien MP tidak hantar konsol_harvest dari lapisan bumbung ID 0 (konsol ID 1)")
	pk.remove_meta("id_lapisan_kawasan")
	pk.global_position = konsol.global_position + Vector2(20.0, 0.0)
	var audio_awal: int = int(Sfx.metrik_audio().get("diputar", 0))
	var data_kesan := {"id": 1, "x": konsol.global_position.x, "y": konsol.global_position.y, "oleh": 1, "sela_harvest": 1.0, "baki": 4}
	mw.call("_main_kesan_konsol_harvest", data_kesan)
	var audio_lokal: int = int(Sfx.metrik_audio().get("diputar", 0))
	var percikan := konsol.get_node_or_null("PercikanApi")
	_semak(bool(konsol.get("animasi_aktif")) and percikan != null and percikan is CPUParticles2D \
			and audio_lokal - audio_awal >= 2 and sentuh.has(1) \
			and int(konsol.get("baki_ketukan")) == 4,
		"C3: Kesan konsol_harvest (pengharvest) main animasi + SFX scrap + chime dapat_item sekali dan baki 4")
	var audio_sebelum_jauh: int = int(Sfx.metrik_audio().get("diputar", 0))
	var data_jauh: Dictionary = data_kesan.duplicate()
	data_jauh["oleh"] = 99
	mw.call("_main_kesan_konsol_harvest", data_jauh)
	var audio_jauh: int = int(Sfx.metrik_audio().get("diputar", 0))
	_semak(audio_jauh - audio_sebelum_jauh >= 1 and bool(konsol.get("animasi_aktif")),
		"C4: Pemain lain nampak/dengar animasi + SFX konsol tanpa chime tempatan berulang")
	var data_drop: Dictionary = DropRef.data_drop_scene(senarai0[0])
	data_drop["jumlah"] = 1
	data_drop["dari_konsol"] = true
	data_drop["x"] = konsol.global_position.x
	data_drop["y"] = konsol.global_position.y
	data_drop["id"] = 1
	var audio_sebelum_drop: int = int(Sfx.metrik_audio().get("diputar", 0))
	mw.call("_on_drop_update", data_drop)
	var audio_selepas_drop: int = int(Sfx.metrik_audio().get("diputar", 0))
	_semak(audio_selepas_drop == audio_sebelum_drop,
		"C5: Mesej drop dari_konsol tidak cipta chime berganda (chime ikut kesan)")
	var data_habis: Dictionary = data_kesan.duplicate()
	data_habis["baki"] = 0
	mw.call("_main_kesan_konsol_harvest", data_habis)
	_semak(int(konsol.get("baki_ketukan")) == 0 and bool(konsol.get("habis")),
		"C6: Kesan baki 0 daripada server menandakan konsol habis di klien")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(not (mw.get("_sentuh_konsol") as Dictionary).has(1),
		"C7: Klien MP berhenti hantar ketukan bila baki 0")
	# Cermin state konsol server: spawn/kemas kini/buang ikut snapshot dunia.
	var data_konsol := [
		{"id": 201, "x": 300.0, "y": 400.0, "rot": 0.0, "baki": 5, "lapisan": 1},
		{"id": 202, "x": 500.0, "y": 420.0, "rot": PI * 0.5, "baki": 4, "lapisan": 1},
		{"id": 203, "x": 700.0, "y": 440.0, "rot": 0.0, "baki": 3, "lapisan": 1},
	]
	mw.call("_on_dunia_update", {"type": "dunia", "meteorit": [], "konsol": data_konsol})
	var c80: Dictionary = mw.get("_konsol_server")
	var c202 = c80.get(202, null)
	var cermin_sah: bool = c80.size() == 3 and c202 is Node2D and c80.has(201) and c80.has(203)
	if cermin_sah:
		var n202 := c202 as Node2D
		var spr202 := n202.get_node_or_null("Sprite2D") as Sprite2D
		cermin_sah = n202.global_position.distance_to(Vector2(500.0, 420.0)) < 0.1 \
			and absf(angle_difference(n202.global_rotation, PI * 0.5)) < 0.001 \
			and int(n202.get("baki_ketukan")) == 4 \
			and int(n202.get("id_lapisan_kawasan")) == 1 \
			and spr202 != null and spr202.scale.is_equal_approx(Vector2(0.025, 0.025))
	data_konsol[1]["baki"] = 2
	data_konsol.remove_at(2)
	mw.call("_on_dunia_update", {"type": "dunia", "meteorit": [], "konsol": data_konsol})
	if cermin_sah:
		cermin_sah = c80.size() == 2 and c80.get(202, null) == c202 \
			and int(c202.get("baki_ketukan")) == 2 and not c80.has(203)
	mw.call("_on_dunia_update", {"type": "dunia", "meteorit": [], "konsol": []})
	var bekas_cermin = mw.get("_bekas_konsol")
	_semak(cermin_sah and c80.is_empty(),
		"C8: Klien MP cermin spawn/baki/buang konsol ikut state server tanpa respawn tempatan")
	if bekas_cermin != null and is_instance_valid(bekas_cermin) and str(bekas_cermin.name) == "KonsolServer":
		bekas_cermin.queue_free()
	mw.queue_free()
	pk.queue_free()
	konsol.queue_free()
	await get_tree().process_frame
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""


func _uji_klien_mp_gelap() -> void:
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.user_id = "1"
	var kaw := KAWASAN_SCRIPT.new() as Node2D
	kaw.position = Vector2(700.0, 0.0)
	add_child(kaw)
	kaw.set_process(false)
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	var pk := _buat_pemain()
	# 18 px dari konsol: dekat dalam jidar sentuh dan dalam kon Flashlight.
	pk.global_position = Vector2(900.0, 517.0)
	var konsol := KONSOL.instantiate() as Area2D
	konsol.position = Vector2(900.0, 535.0)
	add_child(konsol)
	await get_tree().process_frame
	konsol.set_process(false)
	# Flashlight kanan + tangan kiri kosong, menghadap bawah ke konsol.
	EquipRef.set_slot_items(pk, {"right_hand": ID_FLASHLIGHT})
	var spr := pk.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	await _tunggu(40)
	kaw.call("_kemas_kini", 0.05)
	_semak(bool(kaw.call("disuluh_untuk_tembakan", konsol.global_position, "")) \
			and not SuluhanRef.konsol_disekat_gelap(pk, konsol.global_position),
		"C2b: Kawasan gelap uji: konsol dalam suluhan Flashlight + tangan kosong")
	var sentuh: Dictionary = mw.get("_sentuh_konsol")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2c: Klien MP hantar konsol_harvest dalam gelap bila konsol disuluh Flashlight + satu tangan kosong")
	# Tidak disuluh dan di luar jidar (pusing ke atas, 40 px > bulatan 35.2 px): tidak hantar, tiada popup.
	sentuh.clear()
	pk.global_position = Vector2(900.0, 495.0)
	pk.remove_meta("suluhan_tolak_masa")
	if spr != null:
		spr.rotation = PI
	await _tunggu(40)
	kaw.call("_kemas_kini", 0.05)
	mw.call("_kemas_kini_harvest_konsol")
	_semak(not sentuh.has(1) and not pk.has_meta("suluhan_tolak_masa"),
		"C2d: Klien MP tidak hantar konsol_harvest dan tiada popup bila konsol di luar jidar/kon/bulatan")
	# Bulatan cahaya kecil keliling pemain (klien MP): 15 px dari konsol, hadap atas.
	pk.global_position = Vector2(900.0, 520.0)
	if spr != null:
		spr.rotation = PI
	await _tunggu(40)
	kaw.call("_kemas_kini", 0.05)
	sentuh.clear()
	_semak(bool(kaw.call("disuluh_bulatan", konsol.global_position)) \
			and not bool(kaw.call("disuluh_flashlight", konsol.global_position)),
		"C2d2: Konsol dalam bulatan cahaya kecil keliling pemain sahaja (di luar kon)")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2d3: Klien MP hantar konsol_harvest bila konsol dalam bulatan cahaya kecil + satu tangan kosong")
	# Lampu Gun kanan + tangan kiri kosong: klien MP hantar konsol_harvest.
	if spr != null:
		spr.rotation = 0.0
	EquipRef.set_slot_items(pk, {"right_hand": ID_GUN},
		{"right_hand": {"id": ID_GUN, "durability": 100, "lamp": true}})
	await _tunggu(50)
	kaw.call("_kemas_kini", 0.05)
	_semak(str(kaw.get("_sumber_jenis")) == "gun" \
			and bool(kaw.call("disuluh_untuk_tembakan", konsol.global_position, "right_hand")),
		"C2e: Lampu Gun kanan menyuluh konsol dalam kawasan gelap")
	sentuh.clear()
	pk.remove_meta("suluhan_tolak_masa")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2f: Klien MP hantar konsol_harvest bila konsol disuluh lampu Gun kanan + tangan kiri kosong")
	# Lampu Gun kiri + tangan kanan kosong.
	sentuh.clear()
	EquipRef.set_slot_items(pk, {"left_hand": ID_GUN},
		{"left_hand": {"id": ID_GUN, "durability": 100, "lamp": true}})
	await _tunggu(50)
	kaw.call("_kemas_kini", 0.05)
	_semak(bool(kaw.call("disuluh_untuk_tembakan", konsol.global_position, "left_hand")),
		"C2g: Lampu Gun kiri menyuluh konsol dalam kawasan gelap")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2h: Klien MP hantar konsol_harvest bila konsol disuluh lampu Gun kiri + tangan kanan kosong")
	# Gun tanpa lampu: tidak hantar + popup.
	sentuh.clear()
	EquipRef.set_slot_items(pk, {"left_hand": ID_GUN},
		{"left_hand": {"id": ID_GUN, "durability": 100}})
	await _tunggu(50)
	kaw.call("_kemas_kini", 0.05)
	pk.remove_meta("suluhan_tolak_masa")
	mw.call("_kemas_kini_harvest_konsol")
	_semak(not sentuh.has(1) and pk.has_meta("suluhan_tolak_masa") \
			and _ada_popup_teks("Can't harvest in the dark"),
		"C2i: Klien MP tidak hantar konsol_harvest + popup merah gelap bila Gun tanpa lampu")
	kaw.queue_free()
	mw.queue_free()
	pk.queue_free()
	konsol.queue_free()
	await get_tree().process_frame
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""


func _uji_server_mp(senarai0: Array, id_dibenarkan: Array) -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	NetworkManager.is_ready = false
	var luas := AQUA.instantiate() as Node2D
	luas.position = POS_AREA
	add_child(luas)
	await get_tree().process_frame
	var sp_m_list := _senarai_spawner_konsol(luas)
	var aktif_m := _konsol_aktif(luas)
	var konsol: Area2D = null
	if not aktif_m.is_empty():
		konsol = aktif_m[0] as Area2D
	var id_awal_m := {}
	for k in aktif_m:
		id_awal_m[int((k as Node).get("id_konsol"))] = true
	var m1_sah: bool = konsol != null and sp_m_list.size() == 3 and id_awal_m.size() == aktif_m.size()
	if m1_sah:
		for sp in sp_m_list:
			var akt_sp: Array = sp.call("senarai_konsol_aktif")
			if akt_sp.size() < 3 or akt_sp.size() > 5:
				m1_sah = false
	_semak(m1_sah,
		"M1: Tiga spawner dan konsol wujud dalam dunia server (TheAquaHusk), setiap section 3-5 konsol aktif")
	if konsol == null:
		luas.queue_free()
		return
	var id_k := int(konsol.get("id_konsol"))
	var email := "konsol.mp@shootingstar.test"
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	var arah_ruang_m: Vector2 = _arah_ruang(konsol)
	var rot_hadap_konsol: float = (-arah_ruang_m).angle() - PI * 0.5
	var pos_dekat: Vector2 = konsol.global_position + arah_ruang_m * 12.0
	srv._dunia = luas
	srv._klien = {1: {
		"email": email, "pos": pos_dekat, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"rot": rot_hadap_konsol + PI * 0.5, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {"left_hand": ID_FLASHLIGHT}, "tool_weapon_dura": {},
		"tool_weapon_uid": {}, "equip_rev": 0, "pos_dihantar": true,
		"konsol_id": 0, "konsol_masa": 0.0,
	}}
	srv._inventori_klien = {email: []}
	_semak(konsol != null and bool(srv.call("_klien_ada_tangan_kosong", 1)),
		"M2: Server cari konsol dunia dan benarkan satu tangan kosong + Flashlight")
	# Klien di lapisan bumbung ID 0 tidak boleh scrap konsol floor ID 1.
	srv._klien[1]["id_lapisan_kawasan"] = 0
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	var popup_lapisan := false
	var drop_lapisan := false
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("type", "")) == "drop":
			drop_lapisan = true
		elif str(m.get("kesan", "")) == "status_popup":
			popup_lapisan = true
	_semak(int(konsol.get("id_lapisan_kawasan")) == 1 \
			and _jumlah_inv_server(srv, email) == 0 and int(konsol.get("baki_ketukan")) == 5 \
			and not drop_lapisan and not popup_lapisan,
		"M2b: Server tolak scrap konsol dari lapisan bumbung ID 0 (tiada drop/popup, baki kekal 5)")
	srv._klien[1]["id_lapisan_kawasan"] = 1
	# Kedua-dua tangan berisi -> ditolak.
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK}
	srv.call("_lombong_konsol", 1, id_k)
	_semak(_jumlah_inv_server(srv, email) == 0 and int(konsol.get("baki_ketukan")) == 5,
		"M3: Server tolak ketukan bila kedua-dua tangan berisi (baki kekal 5)")
	# Dalam kawasan gelap: di luar kon (hadap 90 darjah) dan di luar bulatan
	# (40 px > 35.2 px) -> ditolak tanpa popup merah gelap.
	var pos_luar_bulat: Vector2 = konsol.global_position + arah_ruang_m * 40.0
	srv._klien[1]["pos"] = pos_luar_bulat
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	var popup_gelap := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_gelap = true
	_semak(_jumlah_inv_server(srv, email) == 0 and int(konsol.get("baki_ketukan")) == 5 \
			and popup_gelap,
		"M3b: Server tolak harvest konsol di luar kon dan bulatan + popup merah gelap (baki kekal 5)")
	# Konsol disuluh Flashlight + satu tangan kosong: boleh harvest dalam gelap.
	srv._klien[1]["pos"] = pos_dekat
	srv._klien[1]["rot"] = rot_hadap_konsol
	srv._klien[1]["rot_visual"] = 0.0
	srv._klien[1]["state"] = "base"
	srv._klien[1]["konsol_id"] = 0
	srv._klien[1]["konsol_masa"] = 0.0
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, konsol.global_position),
		"M3c: Server suluh konsol dengan Flashlight klien (hadap kiri ke konsol)")
	_semak(not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"M3d: Server benarkan harvest konsol dalam gelap bila disuluh Flashlight")
	# Lampu Gun kanan + tangan kiri kosong juga menyuluh konsol.
	srv._klien[1]["tool_weapon"] = {"right_hand": ID_GUN}
	srv._klien[1]["tool_weapon_upgrade"] = {"right_hand": {"lamp": true}}
	srv._klien[1]["tool_weapon_dura"] = {"right_hand": 100}
	_semak(SuluhanRef.server_tembakan_boleh(srv, 1, konsol.global_position, "right_hand") \
			and not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position),
		"M3e: Server benarkan konsol disuluh lampu Gun kanan + tangan kiri kosong")
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	srv._klien[1]["tool_weapon_upgrade"] = {}
	srv._klien[1]["tool_weapon_dura"] = {}
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	var inv: Array = srv.call("_konteks_inventori_email", email)
	var jumlah_inv: int = 0
	var semua_dalam: bool = true
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY:
			jumlah_inv += int(e.get("kuantiti", 0))
			if not id_dibenarkan.has(str(e.get("id", ""))):
				semua_dalam = false
	var drop_msg: Array = []
	var kesan_msg: Array = []
	var popup_m4 := false
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("type", "")) == "drop":
			drop_msg.append(m)
		elif str(m.get("type", "")) == "kesan" and str(m.get("kesan", "")) == "konsol_harvest":
			kesan_msg.append(m)
		elif str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_m4 = true
	var ikon_mp_sah: bool = true
	var nama_mp_sah: bool = true
	for e in inv:
		if typeof(e) == TYPE_DICTIONARY:
			var ip := str(e.get("ikon_path", ""))
			if ip == "" or not ResourceLoader.exists(ip):
				ikon_mp_sah = false
			var nm := str(e.get("nama", ""))
			if nm != "Electronic Component" and nm != "Cable" and nm != "Fuse" and nm != "Battery":
				nama_mp_sah = false
	var drop_sah: bool = drop_msg.size() == 1
	for m in drop_msg:
		if not bool(m.get("dari_konsol", false)) or int(m.get("jumlah", 0)) != 1:
			drop_sah = false
	_semak(jumlah_inv == 1 and semua_dalam and drop_sah and ikon_mp_sah and nama_mp_sah \
			and int(konsol.get("baki_ketukan")) == 4 and int(konsol.get("hp")) == 8 \
			and not popup_m4,
		"M4: Server benarkan konsol disuluh Flashlight dalam gelap: tepat 1 item DropComponent (baki 4, HP 8) + 1 mesej drop dari_konsol, tiada popup")
	_semak(kesan_msg.size() == 1 and int(kesan_msg[0].get("id", 0)) == id_k \
			and int(kesan_msg[0].get("oleh", 0)) == 1 and int(kesan_msg[0].get("baki", -1)) == 4 \
			and is_equal_approx(float(kesan_msg[0].get("sela_harvest", 0.0)), 1.0),
		"M5: Server siar satu kesan konsol_harvest untuk animasi/SFX/chime dengan baki 4")
	# Jauh 25 px tetapi masih disuluh Flashlight: semakan jarak dekat mesti tolak.
	var pos_jauh_disuluh: Vector2 = konsol.global_position + arah_ruang_m * 25.0
	srv._klien[1]["pos"] = pos_jauh_disuluh
	srv._klien[1]["rot"] = rot_hadap_konsol
	srv._klien[1]["rot_visual"] = 0.0
	srv._klien[1]["state"] = "base"
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	srv._klien[1]["tool_weapon_upgrade"] = {}
	srv._klien[1]["tool_weapon_dura"] = {}
	var inv_sblm_jauh: int = _jumlah_inv_server(srv, email)
	var baki_sblm_jauh: int = int(konsol.get("baki_ketukan"))
	var disuluh_jauh: bool = not SuluhanRef.server_konsol_disekat_gelap(srv, 1, konsol.global_position)
	var dalam_jauh: bool = bool(konsol.call("dalam_jidar_harvest", pos_jauh_disuluh))
	srv.call("_lombong_konsol", 1, id_k)
	_semak(disuluh_jauh and not dalam_jauh \
			and _jumlah_inv_server(srv, email) == inv_sblm_jauh \
			and int(konsol.get("baki_ketukan")) == baki_sblm_jauh,
		"M5b: Server tolak konsol dari 25 px walaupun disuluh Flashlight (di luar jidar sentuh dekat)")
	srv._klien[1]["pos"] = pos_dekat
	# Uji logik drop konsol lama di luar kawasan gelap (matikan proses kawasan
	# supaya rect gelap kekal jauh dari konsol sepanjang ujian ini).
	luas.set_process(false)
	luas.set("kawasan_gelap_lokal", Rect2(100000.0, 100000.0, 10.0, 10.0))
	# Sela: panggilan serta-merta ditolak; selepas sela diterima.
	srv.call("_lombong_konsol", 1, id_k)
	var selepas_sela: int = _jumlah_inv_server(srv, email)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, id_k)
	var selepas_ulang: int = _jumlah_inv_server(srv, email)
	_semak(selepas_sela == 1 and selepas_ulang == 2 and int(konsol.get("baki_ketukan")) == 3,
		"M6: Server hadkan sela kemudian benarkan ketukan berulang (1 -> 2 item, baki 3)")
	# Jauh dari konsol ditolak (baki tidak berkurang).
	srv._klien[1]["pos"] = pos_dekat + Vector2(500.0, 0.0)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, id_k)
	_semak(_jumlah_inv_server(srv, email) == 2 and int(konsol.get("baki_ketukan")) == 3,
		"M7: Server tolak ketukan bila pemain jauh dari konsol")
	# Dekat semula: habiskan baki 3 ketukan -> jumlah 5; ketukan ke-6 ditolak.
	srv._klien[1]["pos"] = pos_dekat
	for i in 3:
		srv._klien[1]["konsol_masa"] = 0.0
		srv.call("_lombong_konsol", 1, id_k)
	_semak(_jumlah_inv_server(srv, email) == 5 and int(konsol.get("baki_ketukan")) == 0 \
			and int(konsol.get("hp")) == 0 and bool(konsol.get("habis")),
		"M8: Server bagi 5 ketukan = 5 item (1 item setiap ketukan), konsol habis")
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, id_k)
	_semak(_jumlah_inv_server(srv, email) == 5,
		"M8b: Server tolak ketukan ke-6 (kekal 5 item)")
	# Server respawn guna spawner section yang sama dengan SP; snapshot dunia bawa state.
	var id_lama := int(konsol.get("id_konsol"))
	var idx_lama := int(konsol.get_meta("titik_spawn", -1))
	var sp_induk_m: Node = konsol.get_parent().get_parent()
	var target_m := int(sp_induk_m.get("target_count"))
	var jumlah_awal_m := aktif_m.size()
	sp_induk_m.set("respawn_time", 0.06)
	var timer_m := sp_induk_m.get_node_or_null("Timer") as Timer
	if timer_m != null:
		timer_m.start(0.06)
	var akhir_respawn := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < akhir_respawn:
		await get_tree().process_frame
		var aktif_cek := _konsol_aktif(luas)
		var ada_baru_cek := false
		for k in aktif_cek:
			if not id_awal_m.has(int((k as Node).get("id_konsol"))):
				ada_baru_cek = true
		if aktif_cek.size() == jumlah_awal_m and ada_baru_cek:
			break
	var aktif_semula := _konsol_aktif(luas)
	var id_baru_ada := false
	var titik_sah := true
	var jumlah_induk := 0
	for k in aktif_semula:
		var idx := int((k as Node).get_meta("titik_spawn", -1))
		var sp_k_induk: Node = (k as Node).get_parent().get_parent()
		var titik_m := _titik_spawner(sp_k_induk)
		if sp_k_induk == sp_induk_m:
			jumlah_induk += 1
			if not id_awal_m.has(int((k as Node).get("id_konsol"))):
				id_baru_ada = idx != idx_lama
		if idx < 0 or idx >= titik_m.size() \
				or (k as Node2D).global_position.distance_to((titik_m[idx] as Marker2D).global_position) > 0.1:
			titik_sah = false
	_semak(aktif_semula.size() == jumlah_awal_m and jumlah_induk == target_m and id_baru_ada and titik_sah,
		"M8c: Server spawner section respawn konsol baharu di titik dinding lain secara rawak selepas respawn_time")
	var senarai_k = srv.call("_senarai_konsol_server")
	var snapshot_sah: bool = typeof(senarai_k) == TYPE_ARRAY
	if snapshot_sah:
		var jumpa: bool = false
		for e in senarai_k:
			if typeof(e) == TYPE_DICTIONARY and not id_awal_m.has(int(e.get("id", 0))) \
					and int(e.get("baki", 0)) == 5 and e.has("x") and e.has("y") and e.has("rot"):
				jumpa = true
		snapshot_sah = jumpa
	_semak(snapshot_sah,
		"M8d: Snapshot dunia server sertakan konsol baharu daripada tiga spawner (id, posisi, rotasi, baki) untuk klien")
	# Simpan dan muat semula inventori MP guna fail JSON server.
	var fail_ada: bool = FileAccess.file_exists(FAIL_INVENTORI)
	var fail_bytes: Variant = FileAccess.get_file_as_bytes(FAIL_INVENTORI) if fail_ada else null
	srv.call("_simpan_inventori")
	srv.set("_inventori_klien", {email: []})
	srv.call("_muat_inventori")
	var inv_muat: Array = srv.call("_konteks_inventori_email", email)
	var jumlah_muat: int = 0
	var ikon_muat_sah: bool = true
	for e in inv_muat:
		if typeof(e) == TYPE_DICTIONARY:
			jumlah_muat += int(e.get("kuantiti", 0))
			if not id_dibenarkan.has(str(e.get("id", ""))):
				ikon_muat_sah = false
			if not ResourceLoader.exists(str(e.get("ikon_path", ""))):
				ikon_muat_sah = false
			var nm_m := str(e.get("nama", ""))
			if nm_m != "Electronic Component" and nm_m != "Cable" and nm_m != "Fuse" and nm_m != "Battery":
				ikon_muat_sah = false
	_semak(jumlah_muat == 5 and ikon_muat_sah,
		"M9: Inventori MP disimpan dan dimuat semula dengan id, nama, ikon_path dan kuantiti")
	# ---- Bulatan cahaya kecil: server MP terima harvest dalam bulatan ----
	# Pulihkan kawasan gelap sebenar (M5 tadi besarkan rect gelap untuk ujian luar kawasan).
	luas.set("kawasan_gelap_lokal", Rect2(-48.0, -330.0, 648.0, 1086.0))
	var konsol_b := KONSOL.instantiate() as Area2D
	konsol_b.name = "KonsolBulatanServer"
	konsol_b.set("id_konsol", 9001)
	luas.add_child(konsol_b)
	konsol_b.global_position = luas.to_global(Vector2(300.0, 500.0))
	konsol_b.set_process(false)
	await get_tree().process_frame
	var pos_b: Vector2 = konsol_b.global_position
	var jejari_b: float = float(luas.call("jejari_bulatan"))
	var pos_dalam_b: Vector2 = pos_b + Vector2(0.0, -18.0)
	var pos_luar_b: Vector2 = pos_b + Vector2(0.0, -40.0)
	srv._klien[1]["pos"] = pos_dalam_b
	srv._klien[1]["rot"] = -PI # hadap atas, membelakangi konsol di bawah
	srv._klien[1]["rot_visual"] = 0.0
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	srv._klien[1]["tool_weapon_upgrade"] = {}
	srv._klien[1]["tool_weapon_dura"] = {}
	srv._klien[1]["konsol_id"] = 0
	srv._klien[1]["konsol_masa"] = 0.0
	var bukan_kon_b: bool = not SuluhanRef.server_tembakan_boleh(srv, 1, pos_b, "left_hand") \
			and not SuluhanRef.server_tembakan_boleh(srv, 1, pos_b, "right_hand")
	_semak(is_equal_approx(jejari_b, 35.2) and bukan_kon_b \
			and not SuluhanRef.server_konsol_disekat_gelap(srv, 1, pos_b),
		"M10a: Server benarkan konsol dalam bulatan cahaya kecil (jejari 35.2 px) walaupun di luar kon")
	ws.mesej.clear()
	var baki_b := int(konsol_b.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 9001)
	var drop_b := false
	var popup_b := false
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("type", "")) == "drop":
			drop_b = true
		elif str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_b = true
	_semak(int(konsol_b.get("baki_ketukan")) == baki_b - 1 and drop_b and not popup_b,
		"M10b: Server terima harvest konsol sah melalui bulatan cahaya kecil (baki 5->4, tiada popup)")
	# Luar bulatan (40 px) dan di luar kon: disekat tanpa popup.
	srv._klien[1]["pos"] = pos_luar_b
	srv._klien[1]["konsol_id"] = 0
	srv._klien[1]["konsol_masa"] = 0.0
	ws.mesej.clear()
	var baki_luar_b := int(konsol_b.get("baki_ketukan"))
	srv.call("_lombong_konsol", 1, 9001)
	var popup_luar_b := false
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")).to_lower().contains("dark"):
			popup_luar_b = true
	_semak(SuluhanRef.server_konsol_disekat_gelap(srv, 1, pos_b) \
			and int(konsol_b.get("baki_ketukan")) == baki_luar_b and popup_luar_b,
		"M10c: Server tolak harvest konsol di luar kon dan bulatan + popup merah gelap")
	# Lampu habis (durability 0): bulatan tak dikira.
	srv._klien[1]["pos"] = pos_dalam_b
	srv._klien[1]["tool_weapon_dura"] = {"left_hand": 0}
	_semak(SuluhanRef.server_konsol_disekat_gelap(srv, 1, pos_b),
		"M10d: Flashlight durability 0 -> bulatan tak dikira, konsol kekal disekat")
	# Lampu Gun berlampu: bulatan aktif; Gun tanpa lampu: tak aktif.
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_GUN}
	srv._klien[1]["tool_weapon_upgrade"] = {"left_hand": {"lamp": true}}
	srv._klien[1]["tool_weapon_dura"] = {"left_hand": 100}
	srv._klien[1]["konsol_id"] = 0
	srv._klien[1]["konsol_masa"] = 0.0
	var gun_lampu_bulat: bool = not SuluhanRef.server_tembakan_boleh(srv, 1, pos_b, "left_hand") \
			and not SuluhanRef.server_konsol_disekat_gelap(srv, 1, pos_b)
	srv._klien[1]["tool_weapon_upgrade"] = {}
	_semak(gun_lampu_bulat and SuluhanRef.server_konsol_disekat_gelap(srv, 1, pos_b),
		"M10e: Bulatan cahaya Gun berlampu diterima server dan padam bila Gun tanpa lampu")
	konsol_b.queue_free()
	await get_tree().process_frame
	if fail_bytes != null:
		var f_pulih := FileAccess.open(FAIL_INVENTORI, FileAccess.WRITE)
		if f_pulih != null:
			f_pulih.store_buffer(fail_bytes)
			f_pulih.close()
	elif FileAccess.file_exists(FAIL_INVENTORI):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FAIL_INVENTORI))
	srv.free()
	luas.queue_free()
	await get_tree().process_frame
	NetworkManager.mod_server = false


func _uji_spawner_respawn(_senarai0: Array) -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	var pos_uji: Array = [
		Vector2(1500.0, 400.0), Vector2(1700.0, 400.0), Vector2(1900.0, 400.0),
		Vector2(2100.0, 400.0), Vector2(2300.0, 400.0),
	]
	var rot_uji: Array = [0.0, PI * 0.5, 0.0, PI * 0.5, 0.0]
	# 1) Undian inicial 3..5 rawak.
	seed(20261229)
	var nilai := {}
	var semua_dalam: bool = true
	for i in 40:
		var sp := _buat_spawner_uji(pos_uji, rot_uji, 3, 5, 30.0)
		add_child(sp)
		var n := _konsol_aktif(sp).size()
		nilai[n] = true
		if n < 3 or n > 5 or n != int(sp.get("target_count")):
			semua_dalam = false
		sp.queue_free()
		await get_tree().process_frame
	_semak(semua_dalam and nilai.has(3) and nilai.has(4) and nilai.has(5),
		"R1: Undian inicial 3-5 konsol aktif rawak (nilai 3, 4 dan 5 muncul)")
	# 2) Konsol habis dibuang dan respawn di titik rawak selepas respawn_time.
	seed(777)
	var sp2 := _buat_spawner_uji(pos_uji, rot_uji, 1, 1, 0.06)
	sp2.position = Vector2(0.0, 2000.0)
	add_child(sp2)
	await get_tree().process_frame
	var r_sah: bool = _konsol_aktif(sp2).size() == 1
	var id_semua := {}
	var indeks_bertukar := {}
	for kitar in 10:
		var aktif := _konsol_aktif(sp2)
		if aktif.size() != 1:
			r_sah = false
			break
		var lama := aktif[0] as Node
		var id_lama := int(lama.get("id_konsol"))
		id_semua[id_lama] = true
		var idx := int(lama.get_meta("titik_spawn", -1))
		if idx < 0 or idx >= pos_uji.size():
			r_sah = false
		else:
			indeks_bertukar[idx] = true
			if (lama as Node2D).global_position.distance_to(sp2.global_position + (pos_uji[idx] as Vector2)) > 0.1:
				r_sah = false
			if absf(angle_difference((lama as Node2D).global_rotation, float(rot_uji[idx]))) > 0.001:
				r_sah = false
		for i in 5:
			if not bool(lama.call("ambil_ketukan")):
				r_sah = false
		if not bool(lama.get("habis")):
			r_sah = false
		var dapat_baru: bool = false
		var akhir := Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < akhir:
			await get_tree().process_frame
			var aktif_kini := _konsol_aktif(sp2)
			if aktif_kini.size() == 1 and int(aktif_kini[0].get("id_konsol")) != id_lama:
				id_semua[int(aktif_kini[0].get("id_konsol"))] = true
				dapat_baru = true
				break
		if not dapat_baru:
			r_sah = false
			break
	_semak(r_sah and id_semua.size() >= 2 and indeks_bertukar.size() >= 2,
		"R2: Konsol habis 5 ketukan dibuang dan respawn di titik dinding rawak dengan id baharu (SP)")
	sp2.queue_free()
	await get_tree().process_frame


func _jumlah_inv_server(srv, email: String) -> int:
	var senarai: Array = srv.call("_konteks_inventori_email", email)
	var n: int = 0
	for e in senarai:
		if typeof(e) == TYPE_DICTIONARY:
			n += int(e.get("kuantiti", 0))
	return n


func _uji_simpan_muat_baharu(senarai0: Array, id_dibenarkan: Array) -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	SaveManager.sesi_mp = false
	SaveManager.hapus_slot(SLOT_UJI)
	_set_inv([])
	var inv = get_node_or_null("/root/InventoryManager")
	if inv == null:
		_semak(false, "S1: InventoryManager wujud untuk ujian simpan/muat item konsol")
		return
	for sc in senarai0:
		var dd: Dictionary = DropRef.data_drop_scene(sc)
		var ikon_tex = null
		if ResourceLoader.exists(str(dd.get("ikon_path", ""))):
			ikon_tex = load(str(dd.get("ikon_path", "")))
		inv.tambah_item({
			"id": str(dd.get("id", "")),
			"nama": str(dd.get("nama", "")),
			"ikon": ikon_tex,
			"scene_path": str(dd.get("scene_path", "")),
		}, true)
	inv.kemas_kini_selepas_batch()
	var ikon_inv_sah: bool = true
	var nama_inv_sah: bool = true
	for e in inv.senarai_barang:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		if str(e.get("id", "")) == "":
			ikon_inv_sah = false
		var ik = e.get("ikon", null)
		if not (ik is Texture2D) or not ResourceLoader.exists((ik as Texture2D).resource_path):
			ikon_inv_sah = false
		var nm := str(e.get("nama", ""))
		if nm != "Electronic Component" and nm != "Cable" and nm != "Fuse" and nm != "Battery":
			nama_inv_sah = false
	_semak(inv.senarai_barang.size() == 4 and ikon_inv_sah and nama_inv_sah,
		"S1: Empat item konsol masuk inventori SP dengan nama dan ikon betul")
	var simpan_ok: bool = SaveManager.simpan_ke_slot(SLOT_UJI)
	var fail: Dictionary = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	var inv_disk: Array = fail.get("inventory_items", [])
	var disk_sah: bool = simpan_ok and inv_disk.size() == 4
	if disk_sah:
		for e in inv_disk:
			if typeof(e) != TYPE_DICTIONARY:
				disk_sah = false
				continue
			var id_e := str(e.get("id", ""))
			var ip := str(e.get("ikon_path", ""))
			if not id_dibenarkan.has(id_e) or not ResourceLoader.exists(ip) \
					or not ResourceLoader.exists(str(e.get("scene_path", ""))) \
					or int(e.get("kuantiti", 0)) != 1:
				disk_sah = false
	_semak(disk_sah,
		"S2: Save SP simpan id, nama, ikon_path, scene_path dan kuantiti empat item konsol")
	SaveManager.tetapkan_slot(SLOT_UJI)
	SaveManager.load_game(get_tree().current_scene)
	var inv2 = get_node_or_null("/root/InventoryManager")
	var muat_sah: bool = inv2 != null and inv2.senarai_barang.size() == 4
	if muat_sah:
		for e in inv2.senarai_barang:
			if typeof(e) != TYPE_DICTIONARY:
				muat_sah = false
				continue
			var id_m := str(e.get("id", ""))
			var ik_m = e.get("ikon", null)
			var nm_m := str(e.get("nama", ""))
			if not id_dibenarkan.has(id_m) or not (ik_m is Texture2D) \
					or not ResourceLoader.exists((ik_m as Texture2D).resource_path) \
					or str(e.get("ikon_path", "")) == "" \
					or (nm_m != "Electronic Component" and nm_m != "Cable" \
						and nm_m != "Fuse" and nm_m != "Battery"):
				muat_sah = false
	_semak(muat_sah, "S3: Load SP pulihkan empat item konsol dengan ikon dan nama")
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.sesi_mp = false
