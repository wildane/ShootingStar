extends Node2D

## Ujian regresi popup English + bulatan cahaya 35.2 px untuk aksi gelap:
## - TEKS_HARVEST/LOMBONG/SCRAP English, warna merah, saiz 7 dan had 700 ms.
## - Broken Wall Console tunjuk popup "Can't harvest in the dark" bila disekat
##   kegelapan; dua tangan penuh tunjuk "Needs one free hand" (SP & MP).
## - Harvest/mine/scrap dibenarkan dalam bulatan 35.2 px keliling pemain
##   walaupun di luar kon; masih disekat di luar kon dan bulatan.
## - Tembakan masih perlukan mob dalam kon (bulatan tidak dipakai).
## - Logik sama untuk SP dan server MP.

const KAWASAN_SCRIPT := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const DropRef := preload("res://scene/Mob/DropComponent.gd")
const KONSOL := preload("res://scene/Area/TheAquaHusk/BrokenWallConsole.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const SARANG_SCRIPT := preload("res://scene/biome_lebah/SarangLebah.gd")
const METEOR := preload("res://scene/meteorite/meteoritecluster.tscn")
const BATU_SCRIPT := preload("res://scene/biome_lebah/BatuLombongBiome.gd")
const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
const ID_FLASHLIGHT := "item_0047"
const ID_PICKAXE := "item_0044"
const ID_DRILL := "item_0045"
const TEKS_HARVEST := "Can't harvest in the dark"
const TEKS_LOMBONG := "Can't mine in the dark"
const TEKS_SCRAP := "Can't scrap in the dark"
const TEKS_TANGAN := "Needs one free hand"

class WsPalsu extends RefCounted:
	var mesej: Array = []
	func get_ready_state() -> int:
		return WebSocketPeer.STATE_OPEN
	func send_text(teks: String) -> int:
		var data = JSON.parse_string(teks)
		if typeof(data) == TYPE_DICTIONARY:
			mesej.append(data)
		return OK
	func close(_kod: int = 1000, _sebab: String = "") -> void:
		pass
	func poll() -> void:
		pass
	func get_available_packet_count() -> int:
		return 0

var lulus: bool = true
var _kaw: Node2D = null
var _pemain: Node2D = null


func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.is_ready = false
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _akar() -> Node:
	var akar := get_tree().current_scene
	if akar == null:
		akar = self
	return akar


func _cari_label(teks: String) -> Label:
	for n in _akar().find_children("*", "Label", true, false):
		if n is Label and str((n as Label).text) == teks:
			return n as Label
	return null


func _bil_label(teks: String) -> int:
	var n: int = 0
	for x in _akar().find_children("*", "Label", true, false):
		if x is Label and str((x as Label).text) == teks:
			n += 1
	return n


func _warna_merah(c: Color) -> bool:
	var u := DropRef.WARNA_POPUP_TOLAK
	return absf(c.r - u.r) < 0.01 and absf(c.g - u.g) < 0.01 \
		and absf(c.b - u.b) < 0.01 and absf(c.a - u.a) < 0.01


func _semak_popup(label: Label, teks: String, awalan: String) -> void:
	_semak(label != null and str(label.text) == teks and _warna_merah(label.get_theme_color("font_color")) \
			and label.get_theme_font_size("font_size") == 7,
		"%s: popup merah saiz 7 dengan teks English \"%s\"" % [awalan, teks])


func _ada_popup_mesej(ws: WsPalsu, teks: String) -> bool:
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("teks", "")) == teks:
			return true
	return false


func _buat_kawasan(ibu: Node = null) -> Node2D:
	var kaw := KAWASAN_SCRIPT.new() as Node2D
	if ibu != null:
		ibu.add_child(kaw)
	else:
		add_child(kaw)
	kaw.set_process(false)
	return kaw


func _buat_pemain(pos: Vector2) -> Node2D:
	var p := ASTRO_SCENE.instantiate() as Node2D
	p.set_meta("local", true)
	add_child(p)
	# Pemain dalam kawasan gelap TheAquaHusk guna ID lapisan 1.
	p.set("id_lapisan_kawasan", 1)
	p.global_position = pos
	p.rotation = 0.0
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	var spr := p.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	return p


func _kemas_kawasan() -> void:
	if _kaw != null and is_instance_valid(_kaw):
		_kaw.call("_kemas_kini", 0.05)


func _pasang(pemain: Node2D, items: Dictionary, data: Dictionary = {}) -> void:
	EquipRef.set_slot_items(pemain, items, data)
	var spr := pemain.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0


func _jalan() -> void:
	await _uji_teks_dan_tangan_sp()
	await _uji_konsol_gelap_dan_mp_klien()
	await _uji_bulatan_sp()
	await _uji_server_mp()
	print("HASIL_AQUAHUSK_POPUP_BULATAN=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)


func _uji_teks_dan_tangan_sp() -> void:
	_semak(SuluhanRef.TEKS_HARVEST == TEKS_HARVEST \
			and SuluhanRef.TEKS_LOMBONG == TEKS_LOMBONG \
			and SuluhanRef.TEKS_SCRAP == TEKS_SCRAP \
			and SuluhanRef.TEKS_TANGAN == TEKS_TANGAN,
		"T0: pemalar teks English sepadan")
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)
	# Tiga popup tolak gelap: teks English, merah, saiz 7, had 700 ms.
	var senarai := [["harvest", TEKS_HARVEST], ["lombong", TEKS_LOMBONG], ["scrap", TEKS_SCRAP]]
	for e in senarai:
		_pemain.remove_meta("suluhan_tolak_masa")
		SuluhanRef.tunjuk_tolak(_pemain, str(e[0]), Vector2(200.0, 220.0))
		_semak_popup(_cari_label(str(e[1])), str(e[1]), "T1_%s" % str(e[0]))
	# Had 700 ms: panggilan kedua serta-merta tidak tambah popup dan masa kekal.
	_pemain.remove_meta("suluhan_tolak_masa")
	var awal := _bil_label(TEKS_HARVEST)
	SuluhanRef.tunjuk_tolak(_pemain, "harvest", Vector2(200.0, 220.0))
	var masa_1 := int(_pemain.get_meta("suluhan_tolak_masa"))
	var lepas_1 := _bil_label(TEKS_HARVEST)
	SuluhanRef.tunjuk_tolak(_pemain, "harvest", Vector2(200.0, 220.0))
	var masa_2 := int(_pemain.get_meta("suluhan_tolak_masa"))
	var lepas_2 := _bil_label(TEKS_HARVEST)
	_semak(lepas_1 == awal + 1 and lepas_2 == lepas_1 and masa_1 == masa_2,
		"T2: popup tolak dihadkan 700 ms (tiada popup berganda)")

	# Broken Wall Console dua tangan penuh (SP): popup "Needs one free hand".
	var konsol := KONSOL.instantiate() as Area2D
	add_child(konsol)
	konsol.global_position = Vector2(500.0, 500.0)
	konsol.set_process(false)
	_pemain.global_position = konsol.global_position + Vector2(10.0, 0.0)
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(30)
	_pemain.remove_meta("suluhan_tolak_masa")
	var awal_t := _bil_label(TEKS_TANGAN)
	var berjaya_penuh: bool = bool(konsol.call("harvest", _pemain))
	var lepas_t := _bil_label(TEKS_TANGAN)
	_semak(not berjaya_penuh and int(konsol.get("baki_ketukan")) == 5 \
			and _pemain.has_meta("suluhan_tolak_masa") and lepas_t == awal_t + 1,
		"T3: SP konsol dua tangan penuh ditolak + popup baru")
	_semak_popup(_cari_label(TEKS_TANGAN), TEKS_TANGAN, "T3b")
	var masa_t := int(_pemain.get_meta("suluhan_tolak_masa"))
	konsol.call("harvest", _pemain)
	_semak(_bil_label(TEKS_TANGAN) == lepas_t \
			and int(_pemain.get_meta("suluhan_tolak_masa")) == masa_t,
		"T3c: popup tangan penuh dihadkan 700 ms")
	konsol.queue_free()
	_pemain.queue_free()
	await _tunggu(30)
	_kaw = null
	_pemain = null


func _uji_konsol_gelap_dan_mp_klien() -> void:
	# SP: konsol dalam gelap tanpa lampu -> popup "Can't harvest in the dark".
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)
	_pasang(_pemain, {"left_hand": "", "right_hand": ""})
	await _tunggu(40)
	_kemas_kawasan()
	var konsol := KONSOL.instantiate() as Area2D
	add_child(konsol)
	konsol.global_position = Vector2(190.0, 200.0)
	konsol.set_process(false)
	await _tunggu(30)
	_kemas_kawasan()
	_pemain.remove_meta("suluhan_tolak_masa")
	var awal := _bil_label(TEKS_HARVEST)
	var berjaya: bool = bool(konsol.call("harvest", _pemain))
	_semak(not berjaya and int(konsol.get("baki_ketukan")) == 5 \
			and _pemain.has_meta("suluhan_tolak_masa") \
			and _bil_label(TEKS_HARVEST) == awal + 1,
		"T4: SP konsol dalam gelap tunjuk popup merah gelap")
	_semak_popup(_cari_label(TEKS_HARVEST), TEKS_HARVEST, "T4b")
	# Laluan sentuh berterusan juga papar popup gelap yang sama.
	_pemain.remove_meta("suluhan_tolak_masa")
	var awal_auto := _bil_label(TEKS_HARVEST)
	konsol.call("_kemas_kini_pemain_harvest", 0.0)
	_semak(_bil_label(TEKS_HARVEST) == awal_auto + 1,
		"T4c: sentuh konsol dalam gelap papar popup merah gelap")
	konsol.queue_free()
	await _tunggu(20)

	# Klien MP: konsol dalam gelap tanpa lampu -> popup gelap English.
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.is_ready = true
	NetworkManager.user_id = "1"
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	var konsol_gelap_mp := KONSOL.instantiate() as Area2D
	add_child(konsol_gelap_mp)
	konsol_gelap_mp.global_position = Vector2(190.0, 200.0)
	konsol_gelap_mp.set_process(false)
	_pemain.global_position = Vector2(200.0, 200.0)
	_pasang(_pemain, {"left_hand": "", "right_hand": ""})
	await _tunggu(40)
	_pemain.remove_meta("suluhan_tolak_masa")
	mw.call("_kemas_kini_harvest_konsol")
	_semak((mw.get("_sentuh_konsol") as Dictionary).is_empty() \
			and _pemain.has_meta("suluhan_tolak_masa") \
			and _cari_label(TEKS_HARVEST) != null,
		"T4d: klien MP konsol dalam gelap tunjuk popup Can't harvest in the dark")
	konsol_gelap_mp.queue_free()
	await _tunggu(20)
	# Klien MP: dua tangan penuh dekat konsol (di luar kawasan gelap) -> popup.
	var konsol_mp := KONSOL.instantiate() as Area2D
	add_child(konsol_mp)
	konsol_mp.global_position = Vector2(1100.0, 1100.0)
	konsol_mp.set_process(false)
	# Di luar kawasan gelap: pemain guna ID lapisan 0.
	_pemain.set("id_lapisan_kawasan", 0)
	_pemain.global_position = konsol_mp.global_position + Vector2(10.0, 0.0)
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(40)
	_pemain.remove_meta("suluhan_tolak_masa")
	var awal_mp := _bil_label(TEKS_TANGAN)
	mw.call("_kemas_kini_harvest_konsol")
	_semak((mw.get("_sentuh_konsol") as Dictionary).is_empty() \
			and _pemain.has_meta("suluhan_tolak_masa") \
			and _bil_label(TEKS_TANGAN) == awal_mp + 1,
		"T5: klien MP konsol dua tangan penuh ditolak + popup Needs one free hand")
	_semak_popup(_cari_label(TEKS_TANGAN), TEKS_TANGAN, "T5b")
	mw.queue_free()
	konsol_mp.queue_free()
	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""
	_pemain.queue_free()
	_kaw.queue_free()
	await _tunggu(30)
	_pemain = null
	_kaw = null


func _uji_bulatan_sp() -> void:
	_kaw = _buat_kawasan()
	_pemain = _buat_pemain(Vector2(200.0, 200.0))
	await _tunggu(100)
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(80)
	_kemas_kawasan()
	await _tunggu(20)
	var jejari: float = float(_kaw.call("jejari_bulatan"))
	var pos_dalam := Vector2(170.0, 200.0) # 30 px kiri: luar kon (hadap bawah), dalam bulatan 35.2 px
	var pos_tepi := Vector2(164.8, 200.0) # 35.2 px: tepi bulatan
	var pos_luar := Vector2(160.0, 200.0) # 40 px: luar kon dan luar bulatan
	_semak(is_equal_approx(jejari, 35.2), "B0: jejari bulatan 35.2 px")
	_semak(bool(_kaw.get("lampu_menyala")) \
			and not bool(_kaw.call("disuluh_flashlight", pos_dalam)) \
			and bool(_kaw.call("disuluh_bulatan", pos_dalam)),
		"B1: sasaran 30 px di luar kon tetapi dalam bulatan cahaya")
	var tepi_ok: bool = not bool(_kaw.call("disuluh_flashlight", pos_tepi)) \
		and bool(_kaw.call("disuluh_bulatan", pos_tepi))
	_semak(tepi_ok, "B1b: jarak tepat 35.2 px masih dalam bulatan")
	_semak(not SuluhanRef.aksi_disekat_gelap(_pemain, pos_dalam) \
			and not SuluhanRef.aksi_disekat_gelap(_pemain, pos_tepi) \
			and SuluhanRef.aksi_disekat_gelap(_pemain, pos_luar),
		"B2: aksi boleh dalam bulatan (termasuk tepi 35.2 px), disekat di luar kedua-dua")
	_semak(not SuluhanRef.tembakan_boleh_mengenai_posisi(_pemain, pos_dalam, "left_hand") \
			and not SuluhanRef.tembakan_boleh_mengenai_posisi(_pemain, pos_tepi, "left_hand"),
		"B3: tembakan masih perlukan mob dalam kon (bulatan tidak dipakai)")

	# Harvest mayat dalam bulatan (di luar kon) dibenarkan.
	var mayat := MAYAT_HUSK.instantiate() as Node2D
	mayat.set("had_harvest", 0)
	mayat.set("jumlah_harvest", 5)
	mayat.set("masa_muncul", 0.0)
	add_child(mayat)
	mayat.global_position = pos_dalam
	mayat.set_process(false)
	mayat.set("_pemain_harvest", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_m := int(mayat.call("baki_harvest"))
	mayat.call("harvest")
	_semak(int(mayat.call("baki_harvest")) == baki_m - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"B4: harvest mayat dalam bulatan 35.2 px (luar kon) dibenarkan")
	# Mayat di luar kedua-dua masih disekat + popup.
	mayat.global_position = pos_luar
	mayat.set("_pemain_harvest", _pemain)
	_pemain.remove_meta("suluhan_tolak_masa")
	var baki_luar := int(mayat.call("baki_harvest"))
	mayat.call("harvest")
	_semak(int(mayat.call("baki_harvest")) == baki_luar \
			and _pemain.has_meta("suluhan_tolak_masa") \
			and _cari_label(TEKS_HARVEST) != null,
		"B4b: harvest mayat di luar kon dan bulatan masih disekat + popup")
	mayat.queue_free()
	await _tunggu(20)

	# Harvest sarang lebah dalam bulatan dibenarkan.
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE})
	await _tunggu(60)
	_kemas_kawasan()
	var sarang := SARANG_SCRIPT.new() as Node2D
	add_child(sarang)
	sarang.global_position = pos_dalam
	sarang.set_process(false)
	sarang.set_deferred("monitoring", false)
	sarang.set("_pemain_harvest", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var madu_awal := int(sarang.get("madu"))
	sarang.call("harvest")
	_semak(int(sarang.get("madu")) == madu_awal - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"B5: harvest sarang lebah dalam bulatan 35.2 px (luar kon) dibenarkan")
	sarang.queue_free()
	await _tunggu(20)

	# Drill meteorit dalam bulatan dibenarkan.
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ID_DRILL})
	await _tunggu(60)
	_kemas_kawasan()
	var meteor := METEOR.instantiate() as Node2D
	add_child(meteor)
	meteor.global_position = pos_dalam
	meteor.set_physics_process(false)
	meteor.set("_pemain_sentuh", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_m := int(meteor.get("hp"))
	meteor.call("take_damage", false)
	_semak(int(meteor.get("hp")) < hp_m \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"B6: drill meteorit dalam bulatan 35.2 px (luar kon) dibenarkan")
	# Meteorit di luar kedua-dua masih disekat + popup.
	meteor.global_position = pos_luar
	meteor.set("_pemain_sentuh", _pemain)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_m_luar := int(meteor.get("hp"))
	meteor.call("take_damage", false)
	_semak(int(meteor.get("hp")) == hp_m_luar \
			and _pemain.has_meta("suluhan_tolak_masa") \
			and _cari_label(TEKS_LOMBONG) != null,
		"B6b: drill meteorit di luar kon dan bulatan masih disekat + popup")
	meteor.queue_free()
	await _tunggu(20)

	# Gali batu dalam bulatan dibenarkan.
	var batu := BATU_SCRIPT.new() as Node2D
	add_child(batu)
	batu.global_position = pos_dalam
	batu.set("_pemain_sentuh", _pemain)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	var hp_b := int(batu.get("hp"))
	batu.call("take_damage")
	_semak(int(batu.get("hp")) == hp_b - 1 \
			and not _pemain.has_meta("suluhan_tolak_masa"),
		"B7: gali batu dalam bulatan 35.2 px (luar kon) dibenarkan")
	batu.queue_free()
	await _tunggu(20)

	# Scrap kapal dalam bulatan (24 px, dekat sentuh 28 px) dibenarkan.
	_pasang(_pemain, {"left_hand": ID_FLASHLIGHT, "right_hand": ""})
	await _tunggu(60)
	_kemas_kawasan()
	var kapal := KAPAL_KECIL.instantiate() as Node2D
	add_child(kapal)
	kapal.set_process(false)
	kapal.set_physics_process(false)
	kapal.global_position = Vector2(176.0, 200.0) # 24 px kiri: luar kon, dalam bulatan
	kapal.set("_rosak", true)
	await _tunggu(20)
	_pemain.remove_meta("suluhan_tolak_masa")
	kapal.call("_on_scrap")
	_semak(bool(kapal.get("_sedang_scrap")) and not _pemain.has_meta("suluhan_tolak_masa"),
		"B8: scrap kapal dalam bulatan 35.2 px (luar kon) dibenarkan")
	kapal.queue_free()
	await _tunggu(20)
	# Scrap di luar kedua-dua disekat + popup (logik kongsi yg dipanggil kapal).
	_pemain.remove_meta("suluhan_tolak_masa")
	var scrap_luar: bool = SuluhanRef.tolak_jika_gelap(_pemain, "scrap", pos_luar)
	_semak(scrap_luar and _pemain.has_meta("suluhan_tolak_masa") \
			and _cari_label(TEKS_SCRAP) != null,
		"B8b: scrap di luar kon dan bulatan masih disekat + popup")

	_pemain.queue_free()
	_kaw.queue_free()
	await _tunggu(30)
	_pemain = null
	_kaw = null


func _uji_server_mp() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	NetworkManager.is_ready = false
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiPopupBulatan"
	add_child(dunia)
	var kaw := _buat_kawasan(dunia)
	kaw.position = Vector2.ZERO
	var srv = load("res://tests/server_uji_aqua.gd").new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws := WsPalsu.new()
	var email := "aqua.popup.bulatan@shootingstar.test"
	var klien := {
		"email": email, "dalam_kapal": false,
		"siap": true, "putus": false, "jenis_sambungan": "ws", "ws": ws,
		"pos": Vector2(200.0, 200.0), "pos_dihantar": true,
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {"left_hand": ID_FLASHLIGHT, "right_hand": ""},
		"tool_weapon_dura": {}, "tool_weapon_uid": {}, "equip_rev": 0,
		"konsol_id": 0, "konsol_masa": 0.0,
	}
	srv.set("_klien", {1: klien})
	srv.set("_inventori_klien", {email: []})
	await _tunggu(40)

	var pos_dalam := Vector2(170.0, 200.0)
	var pos_luar := Vector2(160.0, 200.0)
	_semak(not SuluhanRef.server_aksi_disekat(srv, klien, pos_dalam) \
			and SuluhanRef.server_aksi_disekat(srv, klien, pos_luar) \
			and not SuluhanRef.server_tembakan_boleh(srv, 1, pos_dalam),
		"M1: server benarkan aksi dalam bulatan 35.2 px (luar kon), sekat di luar kedua-dua, tembakan kekal kon")
	klien["tool_weapon"] = {"left_hand": ID_PICKAXE}
	_semak(SuluhanRef.server_aksi_disekat(srv, klien, pos_dalam),
		"M1b: tanpa lampu menyala, bulatan tidak membenarkan aksi")
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}

	# Teks popup server English untuk harvest/lombong/scrap.
	for e in [["harvest", TEKS_HARVEST], ["lombong", TEKS_LOMBONG], ["scrap", TEKS_SCRAP]]:
		ws.mesej.clear()
		var ditolak: bool = SuluhanRef.server_tolak_aksi_gelap(srv, 1, str(e[0]), pos_luar)
		_semak(ditolak and _ada_popup_mesej(ws, str(e[1])),
			"M2_%s: server hantar status_popup \"%s\"" % [str(e[0]), str(e[1])])

	# Konsol server: popup gelap + popup tangan penuh (had 700 ms).
	var konsol := KONSOL.instantiate() as Area2D
	konsol.name = "KonsolUjiPopup"
	konsol.set("id_konsol", 9101)
	dunia.add_child(konsol)
	konsol.global_position = Vector2(200.0, 218.0)
	konsol.set_process(false)
	await _tunggu(20)
	var id_k := int(konsol.get("id_konsol"))
	# Di luar kon/bulatan (hadap atas, 48 px) -> popup gelap English.
	klien["pos"] = Vector2(200.0, 170.0)
	klien["rot_visual"] = PI
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT}
	klien["konsol_id"] = 0
	klien["konsol_masa"] = 0.0
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	_semak(int(konsol.get("baki_ketukan")) == 5 and _ada_popup_mesej(ws, TEKS_HARVEST),
		"M3: server konsol gelap tolak + status_popup \"%s\"" % TEKS_HARVEST)
	# Dua tangan penuh dekat konsol yang disuluh -> popup tangan penuh.
	klien["pos"] = Vector2(200.0, 200.0)
	klien["rot_visual"] = 0.0
	klien["tool_weapon"] = {"left_hand": ID_FLASHLIGHT, "right_hand": ID_PICKAXE}
	klien.erase("konsol_tangan_tolak_ms")
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	_semak(int(konsol.get("baki_ketukan")) == 5 and _ada_popup_mesej(ws, TEKS_TANGAN),
		"M4: server konsol dua tangan penuh tolak + status_popup \"%s\"" % TEKS_TANGAN)
	ws.mesej.clear()
	srv.call("_lombong_konsol", 1, id_k)
	_semak(not _ada_popup_mesej(ws, TEKS_TANGAN),
		"M4b: server popup tangan penuh dihadkan 700 ms")

	srv.free()
	dunia.queue_free()
	await _tunggu(20)
	NetworkManager.mod_server = false
