extends Node2D

## Ujian regresi bug bot luar TheAquaHusk:
## - Bot/NPC di lapisan luar (0) tidak disekat semakan gelap walaupun posisi
##   atau sasaran berada dalam rect KawasanGelap.
## - status_popup keluar dari server hanya untuk id berkaitan; klien menolak
##   id kosong / id pemain lain.
## - Popup tempatan "Can't mine in the dark" tidak muncul pada skrin pemain
##   dalam TheAquaHusk akibat bot/NPC melombong meteorit cermin luar.

const KawasanRef := preload("res://scene/Area/TheAquaHusk/KegelapanAquaHusk.gd")
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")
const AstroScene := preload("res://scene/astro/astro2.tscn")
const EquipRef := preload("res://scene/astro/EquipSenjata.gd")
const MeteorScene := preload("res://scene/meteorite/meteoritecluster.tscn")
const MultiplayerWorldRef := preload("res://scene/level_3/MultiplayerWorld.gd")
const ServerUjiRef := preload("res://tests/server_uji_aqua.gd")
const DropRef := preload("res://scene/Mob/DropComponent.gd")
const ID_DRILL := "item_0045"
const ID_FLASHLIGHT := "item_0047"
const TEKS_LOMBONG := "Can't mine in the dark"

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
	NetworkManager.user_id = ""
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
	return akar if akar != null else self


func _ada_popup_gelap() -> bool:
	for n in _akar().find_children("*", "Label", true, false):
		if n is Label and str((n as Label).text) == TEKS_LOMBONG:
			return true
	return false


func _buat_kawasan(ibu: Node = null) -> Node2D:
	var kaw := KawasanRef.new() as Node2D
	if ibu != null:
		ibu.add_child(kaw)
	else:
		add_child(kaw)
	kaw.set_process(false)
	return kaw


func _buat_pemain(pos: Vector2, lapisan: int, local: bool = true) -> Node2D:
	var p := AstroScene.instantiate() as Node2D
	p.set_meta("local", local)
	if not local and p.is_in_group("Player"):
		p.remove_from_group("Player")
	add_child(p)
	p.set("id_lapisan_kawasan", lapisan)
	p.global_position = pos
	p.rotation = 0.0
	var sm = p.get_node_or_null("StateMachine")
	if sm != null:
		sm.set_physics_process(false)
	var spr := p.get_node_or_null("SpriteBase") as Node2D
	if spr != null:
		spr.rotation = 0.0
	return p


func _buat_mirror_meteor(pos: Vector2, id: String = "7") -> Area2D:
	var met := MeteorScene.instantiate() as Area2D
	met.set_meta("dari_server", true)
	met.set_meta("id_server", id)
	met.set_meta(LapisanRef.META_ID_LAPISAN, LapisanRef.ID_LUAR)
	met.set_physics_process(false)
	met.set_process(false)
	met.set("speed", 0.0)
	met.set("rotation_speed", 0.0)
	add_child(met)
	met.global_position = pos
	return met


func _rekod_klien(email: String, ws: WsPalsu, lapisan: int, jenis: String = "ws", ada_lapisan: bool = true) -> Dictionary:
	var k := {
		"jenis_sambungan": jenis, "ws": ws, "enet_id": 0,
		"email": email, "nama": "Uji", "dalam_kapal": false,
		"siap": true, "putus": false, "pos_dihantar": true,
		"pos": Vector2(200.0, 200.0), "lokasi": Vector2(200.0, 200.0),
		"rot": 0.0, "rot_visual": 0.0, "state": "base",
		"tool_weapon": {"right_hand": ID_DRILL},
		"tool_weapon_dura": {}, "tool_weapon_upgrade": {},
		"tool_weapon_uid": {}, "equip_rev": 0,
		"konsol_id": 0, "konsol_masa": 0.0,
	}
	if ada_lapisan:
		k["id_lapisan_kawasan"] = lapisan
	return k


func _ada_popup_untuk(ws: WsPalsu, id: String, teks: String) -> bool:
	for m in ws.mesej:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("kesan", "")) == "status_popup" \
				and str(m.get("id", "")) == id and str(m.get("teks", "")) == teks:
			return true
	return false


func _jalan() -> void:
	await _uji_server_bot_npc()
	await _uji_mp_klien_popup_dan_meteor()
	await _uji_npc_rekod_lapisan()
	print("HASIL_BOT_LUAR_GELAP_POPUP=%s" % ("LULUS" if lulus else "GAGAL"))
	get_tree().quit(0 if lulus else 1)


func _uji_server_bot_npc() -> void:
	NetworkManager.mod_server = true
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiBot"
	add_child(dunia)
	var kaw := _buat_kawasan(dunia)
	kaw.position = Vector2.ZERO
	var srv = ServerUjiRef.new()
	add_child(srv)
	srv.set("_dunia", dunia)
	var ws_pemain := WsPalsu.new()
	var ws_bot := WsPalsu.new()
	var ws_npc := WsPalsu.new()
	var klien_manusia := _rekod_klien("pemain@shootingstar.test", ws_pemain, 1)
	var klien_bot := _rekod_klien("bot@shootingstar.test", ws_bot, 0)
	var klien_npc := _rekod_klien("npc.pesa@shootingstar.test", ws_npc, 0, "npc")
	var klien_npc_lama := _rekod_klien("npc.pesa@shootingstar.test", ws_npc, 0, "npc", false)
	srv.set("_klien", {1: klien_manusia, 2: klien_bot, 3: klien_npc})
	srv.set("_inventori_klien", {
		"pemain@shootingstar.test": [], "bot@shootingstar.test": [],
		"npc.pesa@shootingstar.test": [],
	})
	await _tunggu(30)
	var pos_gelap := Vector2(200.0, 200.0)
	_semak(bool(kaw.call("dalam_kawasan", pos_gelap)),
		"G1: posisi ujian memang dalam rect KawasanGelap")

	# Bot luar lapisan 0: posisi semasa dan sasaran dalam rect gelap tetap
	# tidak dikira gelap dan tidak ditolak.
	_semak(not SuluhanRef.server_ada_dalam_gelap(srv, klien_bot, pos_gelap) \
			and not SuluhanRef.server_aksi_disekat(srv, klien_bot, pos_gelap),
		"G2: bot luar (id_lapisan 0) tidak disekat walaupun posisi/sasaran dalam rect gelap")
	ws_pemain.mesej.clear()
	ws_bot.mesej.clear()
	var ditolak_bot: bool = SuluhanRef.server_tolak_aksi_gelap(srv, 2, "lombong", pos_gelap)
	_semak(not ditolak_bot and ws_bot.mesej.is_empty() and ws_pemain.mesej.is_empty(),
		"G3: bot luar tidak ditolak dan tiada popup dihantar kepada sesiapa")

	# NPC luar lapisan 0 (termasuk rekod lama tanpa id_lapisan_kawasan): tidak
	# disekat oleh rect gelap.
	_semak(not SuluhanRef.server_ada_dalam_gelap(srv, klien_npc, pos_gelap) \
			and not SuluhanRef.server_ada_dalam_gelap(srv, klien_npc_lama, pos_gelap) \
			and not SuluhanRef.server_aksi_disekat(srv, klien_npc_lama, pos_gelap),
		"G4: NPC luar (id_lapisan 0 / rekod lama tanpa id) tidak disekat")

	# Pemain sebenar dalam gelap: peraturan lama kekal (disekat + popup id sendiri).
	ws_pemain.mesej.clear()
	ws_bot.mesej.clear()
	var ditolak_manusia: bool = SuluhanRef.server_tolak_aksi_gelap(srv, 1, "lombong", pos_gelap)
	_semak(ditolak_manusia and _ada_popup_untuk(ws_pemain, "1", TEKS_LOMBONG) \
			and ws_bot.mesej.is_empty(),
		"G5: pemain sebenar dalam gelap tetap ditolak; popup hanya untuk id 1")

	# Bot/NPC yang berada dalam gelap (lapisan 1): popup hanya kepada id bot
	# itu sendiri, bukan pada skrin pemain lain.
	klien_bot["id_lapisan_kawasan"] = 1
	ws_pemain.mesej.clear()
	ws_bot.mesej.clear()
	var ditolak_bot_dalam: bool = SuluhanRef.server_tolak_aksi_gelap(srv, 2, "lombong", pos_gelap)
	_semak(ditolak_bot_dalam and _ada_popup_untuk(ws_bot, "2", TEKS_LOMBONG) \
			and ws_pemain.mesej.is_empty(),
		"G6: status_popup bot dalam gelap hanya dihantar kepada id bot (tiada pada pemain lain)")

	srv.queue_free()
	dunia.queue_free()
	await _tunggu(30)
	NetworkManager.mod_server = false


func _uji_mp_klien_popup_dan_meteor() -> void:
	_kaw = _buat_kawasan()
	_kaw.position = Vector2.ZERO
	_pemain = _buat_pemain(Vector2(200.0, 200.0), 1)
	EquipRef.set_slot_items(_pemain, {"right_hand": ID_DRILL, "left_hand": ""})
	var met := _buat_mirror_meteor(Vector2(200.0, 220.0))
	await _tunggu(60)

	# Pemain sebenar dalam floor (lapisan 1) tidak boleh menyentuh meteorit
	# cermin luar (lapisan 0) di koordinat bertindih, dan tiada popup gelap.
	_pemain.remove_meta("suluhan_tolak_masa")
	NetworkManager.aktif = true
	NetworkManager.is_ready = true
	NetworkManager.user_id = "2"
	var mw := Node2D.new()
	mw.set_script(MultiplayerWorldRef)
	add_child(mw)
	mw.set_physics_process(false)
	mw.set_process(false)
	mw.set("_meteorit", {"7": met})
	_semak(not bool(mw.call("_pemain_sentuh_meteorit", _pemain, met)) \
			and str(mw.call("_meteorit_disentuh_pemain", _pemain)) == "" \
			and not _pemain.has_meta("suluhan_tolak_masa") and not _ada_popup_gelap(),
		"G7: pemain lapisan 1 tidak cetuskan popup gelap pada meteorit cermin lapisan 0")

	# Laluan sentuh meteorit cermin sendiri (body_entered) juga tidak popup.
	met.set("_pemain_sentuh", _pemain)
	met.call("_kemas_kini_lombong_pemain")
	await _tunggu(20)
	_semak(not _pemain.has_meta("suluhan_tolak_masa") and not _ada_popup_gelap() \
			and met.get("_pemain_sentuh") != _pemain,
		"G8: _kemas_kini_lombong_pemain abaikan pemain lapisan berbeza tanpa popup")

	# Bot luar lapisan 0 boleh melombong meteorit cermin lapisan 0 (tidak
	# ditolak oleh semakan gelap walaupun koordinat dalam rect KawasanGelap).
	var bot_luar := _buat_pemain(Vector2(200.0, 220.0), 0, false)
	EquipRef.set_slot_items(bot_luar, {"right_hand": ID_DRILL, "left_hand": ""})
	await _tunggu(30)
	met.set_meta("id_lapisan_kawasan", LapisanRef.ID_LUAR)
	_semak(bool(mw.call("_pemain_sentuh_meteorit", bot_luar, met)) \
			and not bot_luar.has_meta("suluhan_tolak_masa") and not _ada_popup_gelap(),
		"G9: bot luar lapisan 0 tidak ditolak oleh semakan gelap TheAquaHusk")

	# Proksi bot/bot jauh (local=false) tidak mencetuskan sentuhan/popup pada
	# klien pemain tempatan.
	met.set("_pemain_sentuh", null)
	met.call("_on_objek_masuk", bot_luar)
	_semak(met.get("_pemain_sentuh") == null,
		"G10: meteorit cermin abaikan proksi jauh/bot dalam _on_objek_masuk")
	bot_luar.remove_meta("suluhan_tolak_masa")
	SuluhanRef.tunjuk_tolak(bot_luar, "lombong", Vector2(200.0, 220.0))
	await _tunggu(20)
	_semak(not bot_luar.has_meta("suluhan_tolak_masa") and not _ada_popup_gelap(),
		"G11: popup tolak untuk proksi jauh/bot tidak dipaparkan pada skrin tempatan")

	# Klien menyemak id status_popup: id lain dan id kosong diabaikan, id
	# sendiri dipaparkan.
	mw.call("_on_kesan_update", {"kesan": "status_popup", "id": "1",
		"teks": TEKS_LOMBONG})
	mw.call("_on_kesan_update", {"kesan": "status_popup", "id": "",
		"teks": TEKS_LOMBONG})
	await _tunggu(30)
	_semak(not _ada_popup_gelap(),
		"G12: status_popup id pemain lain / id kosong tidak dipaparkan")
	mw.call("_on_kesan_update", {"kesan": "status_popup", "id": "2",
		"teks": TEKS_LOMBONG})
	await _tunggu(30)
	_semak(_ada_popup_gelap(),
		"G13: status_popup id sendiri dipaparkan pada skrin pemain berkaitan")

	NetworkManager.aktif = false
	NetworkManager.is_ready = false
	NetworkManager.user_id = ""
	mw.queue_free()
	met.queue_free()
	bot_luar.queue_free()
	_pemain.queue_free()
	_kaw.queue_free()
	await _tunggu(30)
	_pemain = null
	_kaw = null


func _uji_npc_rekod_lapisan() -> void:
	var dunia := Node2D.new()
	dunia.name = "DuniaUjiNpcLapisan"
	add_child(dunia)
	var kaw := _buat_kawasan(dunia)
	kaw.position = Vector2.ZERO
	var srv = ServerUjiRef.new()
	add_child(srv)
	srv.set("_dunia", dunia)
	srv.set("_klien", {})
	srv.call("_mula_npc_dunia")
	await _tunggu(40)
	var id_npc := int(srv.get("_npc_id"))
	var semua: Dictionary = srv.get("_klien")
	var k: Dictionary = semua.get(id_npc, {})
	_semak(id_npc > 0 and k.has("id_lapisan_kawasan") and int(k.get("id_lapisan_kawasan", -1)) == 0,
		"G14: rekod NPC ada id_lapisan_kawasan=0")
	var host = srv.get("_npc_host")
	var pn = host.call("pemain_npc") if host != null and host.has_method("pemain_npc") else null
	if pn != null and is_instance_valid(pn):
		pn.set("id_lapisan_kawasan", 1)
		srv.call("_kemas_kini_npc")
		var k1: Dictionary = semua.get(id_npc, {})
		_semak(int(k1.get("id_lapisan_kawasan", -1)) == 1,
			"G15: _kemas_kini_npc segerakkan id_lapisan_kawasan semasa (1)")
		pn.set("id_lapisan_kawasan", 0)
		srv.call("_kemas_kini_npc")
		var k0: Dictionary = semua.get(id_npc, {})
		_semak(int(k0.get("id_lapisan_kawasan", -1)) == 0,
			"G16: _kemas_kini_npc segerakkan semula id_lapisan_kawasan (0)")
	else:
		_semak(false, "G15: pemain NPC wujud untuk ujian segerak lapisan")
	srv.queue_free()
	dunia.queue_free()
	await _tunggu(30)
