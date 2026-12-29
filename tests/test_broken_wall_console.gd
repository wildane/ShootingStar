extends Node2D

## Ujian headless Broken Wall Console TheAquaHusk:
## - Art broken_console_top.webp (600x520) dan shader gelap/kabur -> terang.
## - Syarat sekurang-kurangnya satu tangan kosong (Flashlight di tangan lain
##   dibenarkan), pemain dalam kapal/mati tidak boleh harvest.
## - Dua roll bebas DropComponent setiap harvest, berulang kali; animasi
##   percikan api + SFX scrap/logam + chime dapat_item.
## - Server MP guna logik DropComponent yang sama: 2 drop + kesan konsol_harvest.

const AQUA := preload("res://scene/Area/TheAquaHusk/TheAquaHusk.tscn")
const KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const DropRef := preload("res://scene/Mob/DropComponent.gd")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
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
	_semak(drop0 != null and senarai0.size() >= 2 and pct0.size() == senarai0.size() \
			and absf(jumlah_pct - 100.0) < 0.01,
		"K3: Konsol ada DropComponent dengan drop_scenes + drop_percentages sepadan")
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
		"K5: gulung_scene pilih ikut berat; dua roll boleh berbeza; data_drop_scene lengkap")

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

	# ---- 5. Harvest SP: syarat tangan, 2 roll, animasi, SFX, berulang ----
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
	_semak(not berjaya_penuh and _jumlah_semua() == 0 and int(konsol2.get("jumlah_harvest")) == 0,
		"K17: SP tolak harvest bila kedua-dua tangan berisi")
	EquipRef.set_slot_items(pk, {"right_hand": ID_FLASHLIGHT})
	var berjaya_1: bool = bool(konsol2.call("harvest", pk))
	var id_1 := _id_dalam_inv()
	var semua_sah: bool = id_1.size() >= 1
	for id_x in id_1:
		if not id_dibenarkan.has(id_x):
			semua_sah = false
	var percikan := konsol2.get_node_or_null("PercikanApi")
	var audio_lepas1: int = int(Sfx.metrik_audio().get("diputar", 0))
	_semak(berjaya_1 and _jumlah_semua() == 2 and semua_sah,
		"K18: Harvest pertama (kiri kosong + kanan Flashlight) bagi tepat 2 item daripada DropComponent")
	_semak(bool(konsol2.get("animasi_aktif")) and percikan != null and percikan is CPUParticles2D \
			and int(konsol2.get("jumlah_harvest")) == 2,
		"K19: Harvest main animasi pergangan/percikan api dan kira jumlah item")
	_semak(Sfx._aliran.has("retak") and Sfx._aliran.has("dapat_item") \
			and audio_lepas1 - audio_awal >= 2,
		"K20: Harvest main SFX scrap logam/elektrik dan chime dapat_item")
	# Harvest berulang; kali ini dua-dua tangan kosong.
	EquipRef.set_slot_items(pk, {})
	var berjaya_2: bool = bool(konsol2.call("harvest", pk))
	_semak(berjaya_2 and _jumlah_semua() == 4 and int(konsol2.get("jumlah_harvest")) == 4,
		"K21: Harvest berulang (dua-dua tangan kosong) tambah 2 item lagi (jumlah 4)")
	# Sentuhan berterusan: ketuk pertama serta-merta, kemudian ikut sela.
	_set_inv([])
	konsol2.call("_kemas_kini_pemain_harvest", 0.0)
	var selepas_sentuh: int = _jumlah_semua()
	konsol2.call("_kemas_kini_pemain_harvest", 0.4)
	var selepas_separuh: int = _jumlah_semua()
	konsol2.call("_kemas_kini_pemain_harvest", 0.7)
	var selepas_sela: int = _jumlah_semua()
	_semak(selepas_sentuh == 2 and selepas_separuh == 2 and selepas_sela == 4,
		"K22: Sentuh berterusan harvest serta-merta kemudian setiap sela_harvest (~1 s)")
	# Dua roll bebas: server helper pulangkan tepat 2 data drop yang sah.
	var drops_srv: Array = konsol2.call("gulung_drop_server")
	var drops_sah: bool = drops_srv.size() == 2
	for d in drops_srv:
		if typeof(d) != TYPE_DICTIONARY or not id_dibenarkan.has(str(d.get("id", ""))) \
				or str(d.get("nama", "")) == "" or str(d.get("scene_path", "")) == "":
			drops_sah = false
	_semak(drops_sah,
		"K23: gulung_drop_server pulangkan tepat 2 data drop DropComponent (dua roll bebas)")
	pk.queue_free()
	konsol2.queue_free()
	await get_tree().process_frame

	# ---- 6. Klien MP: sentuh/kesan/drop melalui MultiplayerWorld -------
	await _uji_klien_mp(senarai0, id_dibenarkan)

	# ---- 7. Server MP: authoritatif, logik & drop sama ----
	await _uji_server_mp(senarai0, id_dibenarkan)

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
	var data_kesan := {"id": 1, "x": konsol.global_position.x, "y": konsol.global_position.y, "oleh": 1, "sela_harvest": 1.0}
	mw.call("_main_kesan_konsol_harvest", data_kesan)
	var audio_lokal: int = int(Sfx.metrik_audio().get("diputar", 0))
	var percikan := konsol.get_node_or_null("PercikanApi")
	_semak(bool(konsol.get("animasi_aktif")) and percikan != null and percikan is CPUParticles2D \
			and audio_lokal - audio_awal >= 2 and sentuh.has(1),
		"C3: Kesan konsol_harvest (pengharvest) main animasi + SFX scrap + chime dapat_item sekali")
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
	_semak(_jumlah_inv_server(srv, email) == 0,
		"M3: Server tolak harvest bila kedua-dua tangan berisi")
	# Satu tangan kosong -> 2 drop + inventori + effect.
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
	var drop_sah: bool = drop_msg.size() == 2
	for m in drop_msg:
		if not bool(m.get("dari_konsol", false)) or int(m.get("jumlah", 0)) != 1:
			drop_sah = false
	_semak(jumlah_inv == 2 and semua_dalam and drop_sah,
		"M4: Server bagi tepat 2 item DropComponent (dua rol) + 2 mesej drop dari_konsol")
	_semak(kesan_msg.size() == 1 and int(kesan_msg[0].get("id", 0)) == 1 \
			and int(kesan_msg[0].get("oleh", 0)) == 1,
		"M5: Server siar satu kesan konsol_harvest untuk animasi/SFX/chime")
	# Sela: panggilan serta-merta ditolak; selepas sela diterima (berulang).
	srv.call("_lombong_konsol", 1, 1)
	var selepas_sela: int = _jumlah_inv_server(srv, email)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, 1)
	var selepas_ulang: int = _jumlah_inv_server(srv, email)
	_semak(selepas_sela == 2 and selepas_ulang == 4,
		"M6: Server hadkan sela kemudian benarkan harvest berulang (2 -> 4 item)")
	# Jauh dari konsol ditolak.
	srv._klien[1]["pos"] = pos_dekat + Vector2(500.0, 0.0)
	srv._klien[1]["konsol_masa"] = 0.0
	srv.call("_lombong_konsol", 1, 1)
	_semak(_jumlah_inv_server(srv, email) == 4,
		"M7: Server tolak harvest bila pemain jauh dari konsol")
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
