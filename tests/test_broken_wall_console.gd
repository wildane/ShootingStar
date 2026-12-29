extends Node2D

## Ujian headless Broken Wall Console TheAquaHusk:
## - Art broken_console_top.webp (600x520) dan shader gelap/kabur -> terang.
## - Syarat sekurang-kurangnya satu tangan kosong (Flashlight di tangan lain
##   dibenarkan), pemain dalam kapal/mati tidak boleh harvest.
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
const SLOT_UJI := "uji_konsol_baharu"
const FAIL_INVENTORI := "user://pemain_inventori.json"
const POS_AREA := Vector2(-312.0, -992.0)
const POS_KONSOL_LOKAL := Vector2(174.0, 150.0)
const ID_FLASHLIGHT := "item_0047"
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


func _jalan() -> void:
	await get_tree().process_frame

	# ---- 1. Art, scene, DropComponent ----
	var tex := load("res://scene/Area/TheAquaHusk/broken_console_top.webp") as Texture2D
	_semak(tex != null and tex.get_size() == Vector2(600.0, 520.0),
		"K1: Art broken_console_top.webp wujud dan bersaiz 600x520")
	var k0 := KONSOL.instantiate() as Area2D
	add_child(k0)
	await get_tree().process_frame
	var spr0 := k0.get_node_or_null("Sprite2D") as Sprite2D
	var mat0 := _material(k0)
	_semak(spr0 != null and spr0.texture == tex and spr0.scale.x < 0.3,
		"K2: Nod BrokenWallConsole guna art broken_console_top.webp dan diskalakan sesuai")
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
	var konsol := luas.get_node_or_null("BrokenWallConsole") as Area2D
	var konsol_dalam_dark: bool = false
	if konsol != null:
		konsol_dalam_dark = bool(luas.call("dalam_kawasan", konsol.global_position)) \
			and konsol.global_position.distance_to(POS_AREA + POS_KONSOL_LOKAL) < 0.1
	_semak(konsol != null and konsol_dalam_dark,
		"K13: BrokenWallConsole dipasang dalam kawasan gelap TheAquaHusk")
	if konsol != null:
		konsol.set_process(false)
		konsol.call("_kemas_kini_cahaya")
	var bahan := _material(konsol) if konsol != null else null
	_semak(bahan != null and not bool(konsol.get("disuluh")) \
			and float(bahan.get_shader_parameter("kabur")) > 0.9 \
			and float(bahan.get_shader_parameter("kecerahan")) <= 0.9,
		"K14: Tanpa suluhan konsol kekal gelap + kabur")
	var p_fl := _buat_pemain()
	p_fl.global_position = konsol.global_position + Vector2(30.0, 0.0) if konsol != null else Vector2.ZERO
	var spr_base := p_fl.get_node("SpriteBase") as Node2D
	spr_base.rotation = PI * 0.5 # arah hadap kiri ke konsol
	EquipRef.set_slot(p_fl, "right_hand", ID_FLASHLIGHT, EquipRef.data_lalai(ID_FLASHLIGHT))
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	var kena_suluh: bool = bool(luas.call("disuluh_flashlight", konsol.global_position)) \
		if konsol != null else false
	if konsol != null:
		konsol.call("_kemas_kini_cahaya")
	_semak(kena_suluh and konsol != null and bool(konsol.get("disuluh")) \
			and bahan != null and float(bahan.get_shader_parameter("kabur")) < 0.05 \
			and float(bahan.get_shader_parameter("kecerahan")) > 1.0,
			"K15: Disuluh kon Flashlight -> konsol terang + tajam (kabur 0)")
	# Keluar cahaya: pusing belakang -> gelap semula.
	EquipRef.set_slot(p_fl, "right_hand", "", {})
	await get_tree().process_frame
	await get_tree().process_frame
	luas.call("_kemas_kini", 0.0)
	if konsol != null:
		konsol.call("_kemas_kini_cahaya")
	_semak(konsol != null and not bool(konsol.get("disuluh")) \
			and float(bahan.get_shader_parameter("kabur")) > 0.9,
		"K16: Flashlight ditanggalkan -> konsol gelap + kabur semula")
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
	pk.global_position = konsol2.global_position + Vector2(25.0, 0.0)
	var id_dibenarkan: Array = []
	for sc in senarai0:
		id_dibenarkan.append(_id_daripada_scene(sc))
	var audio_awal: int = int(Sfx.metrik_audio().get("diputar", 0))
	EquipRef.set_slot_items(pk, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK})
	var berjaya_penuh: bool = bool(konsol2.call("harvest", pk))
	_semak(not berjaya_penuh and _jumlah_semua() == 0 and int(konsol2.get("jumlah_harvest")) == 0 \
			and int(konsol2.get("baki_ketukan")) == 5,
		"K17: SP tolak ketukan bila kedua-dua tangan berisi (baki kekal 5)")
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
	pk_auto.global_position = konsol_auto.global_position + Vector2(25.0, 0.0)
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
	pk_auto.queue_free()
	konsol_auto.queue_free()
	pk.queue_free()
	konsol2.queue_free()
	await get_tree().process_frame

	# ---- 6. Klien MP: sentuh/kesan/drop melalui MultiplayerWorld -------
	await _uji_klien_mp(senarai0, id_dibenarkan)

	# ---- 7. Server MP: authoritatif, logik & drop sama ----
	await _uji_server_mp(senarai0, id_dibenarkan)

	# ---- 8. Item konsol dalam inventori SP: simpan dan muat semula ----
	await _uji_simpan_muat_baharu(senarai0, id_dibenarkan)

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
	pk.global_position = konsol.global_position + Vector2(25.0, 0.0)
	var sentuh: Dictionary = mw.get("_sentuh_konsol")
	EquipRef.set_slot_items(pk, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK})
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.is_empty(),
		"C1: Klien MP tidak hantar konsol_harvest bila kedua-dua tangan berisi")
	EquipRef.set_slot_items(pk, {"right_hand": ID_FLASHLIGHT})
	mw.call("_kemas_kini_harvest_konsol")
	_semak(sentuh.has(1),
		"C2: Klien MP hantar konsol_harvest bila tangan kosong + Flashlight dan menyentuh konsol")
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
	var konsol := luas.get_node_or_null("BrokenWallConsole") as Area2D
	_semak(konsol != null, "M1: Konsol wujud dalam dunia server (TheAquaHusk)")
	if konsol == null:
		luas.queue_free()
		return
	var email := "konsol.mp@shootingstar.test"
	var srv = load("res://server/server.gd").new()
	var ws := WsPalsu.new()
	var pos_dekat: Vector2 = konsol.global_position + Vector2(30.0, 0.0)
	srv._dunia = luas
	srv._klien = {1: {
		"email": email, "pos": pos_dekat, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"tool_weapon": {"left_hand": ID_FLASHLIGHT}, "tool_weapon_dura": {},
		"tool_weapon_uid": {}, "equip_rev": 0, "pos_dihantar": true,
		"konsol_id": 0, "konsol_masa": 0.0,
	}}
	srv._inventori_klien = {email: []}
	_semak(konsol != null and bool(srv.call("_klien_ada_tangan_kosong", 1)),
		"M2: Server cari konsol dunia dan benarkan satu tangan kosong + Flashlight")
	# Kedua-dua tangan berisi -> ditolak.
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_KAPAK}
	srv.call("_lombong_konsol", 1, 1)
	_semak(_jumlah_inv_server(srv, email) == 0 and int(konsol.get("baki_ketukan")) == 5,
		"M3: Server tolak ketukan bila kedua-dua tangan berisi (baki kekal 5)")
	# Satu tangan kosong -> 1 drop + inventori + effect.
	srv._klien[1]["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, 1)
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
	for m in ws.mesej:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("type", "")) == "drop":
			drop_msg.append(m)
		elif str(m.get("type", "")) == "kesan" and str(m.get("kesan", "")) == "konsol_harvest":
			kesan_msg.append(m)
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
			and int(konsol.get("baki_ketukan")) == 4 and int(konsol.get("hp")) == 8,
		"M4: Server bagi tepat 1 item DropComponent bagi ketukan pertama (baki 4, HP 8) + 1 mesej drop dari_konsol dengan ikon dan nama betul")
	_semak(kesan_msg.size() == 1 and int(kesan_msg[0].get("id", 0)) == 1 \
			and int(kesan_msg[0].get("oleh", 0)) == 1 and int(kesan_msg[0].get("baki", -1)) == 4 \
			and is_equal_approx(float(kesan_msg[0].get("sela_harvest", 0.0)), 1.0),
		"M5: Server siar satu kesan konsol_harvest untuk animasi/SFX/chime dengan baki 4")
	# Sela: panggilan serta-merta ditolak; selepas sela diterima.
	srv.call("_lombong_konsol", 1, 1)
	var selepas_sela: int = _jumlah_inv_server(srv, email)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, 1)
	var selepas_ulang: int = _jumlah_inv_server(srv, email)
	_semak(selepas_sela == 1 and selepas_ulang == 2 and int(konsol.get("baki_ketukan")) == 3,
		"M6: Server hadkan sela kemudian benarkan ketukan berulang (1 -> 2 item, baki 3)")
	# Jauh dari konsol ditolak (baki tidak berkurang).
	srv._klien[1]["pos"] = pos_dekat + Vector2(500.0, 0.0)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, 1)
	_semak(_jumlah_inv_server(srv, email) == 2 and int(konsol.get("baki_ketukan")) == 3,
		"M7: Server tolak ketukan bila pemain jauh dari konsol")
	# Dekat semula: habiskan baki 3 ketukan -> jumlah 5; ketukan ke-6 ditolak.
	srv._klien[1]["pos"] = pos_dekat
	for i in 3:
		srv._klien[1]["konsol_masa"] = 0.0
		srv.call("_lombong_konsol", 1, 1)
	_semak(_jumlah_inv_server(srv, email) == 5 and int(konsol.get("baki_ketukan")) == 0 \
			and int(konsol.get("hp")) == 0 and bool(konsol.get("habis")),
		"M8: Server bagi 5 ketukan = 5 item (1 item setiap ketukan), konsol habis")
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, 1)
	_semak(_jumlah_inv_server(srv, email) == 5,
		"M8b: Server tolak ketukan ke-6 (kekal 5 item)")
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
