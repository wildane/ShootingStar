extends Node

## Sinkron multiplayer dalam level:
## - Hantar posisi pemain tempatan ke server.
## - Papar pemain lain sebagai nod Astro2 tanpa kamera dan tanpa kawalan.
## - Papar meteorit dan objek dunia lain daripada snapshot server.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const METEOR_SCENE := preload("res://scene/meteorite/meteoritecluster.tscn")
const KESAN_TELEPORT := preload("res://scene/level_3/build_system/doorway/KesanTeleport.gd")
const HUSK_SCENE := preload("res://scene/Mob/HuskLurker/HuskLurker.tscn")
const RAIDER_SCENE := preload("res://scene/Mob/HuskLurkerRaider/HuskLurkerRaider.tscn")
const BOSS_SCENE := preload("res://scene/Mob/AquaHuskMiniBoss/AquaHuskMiniBoss.tscn")
const LEBAH_SCENE := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const KAPAL_LOMBONG_SCENE := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")
const JARAK_HANTAR := 0.05

var _pemain_jauh: Dictionary = {} # id -> Node2D
var _posisi_sasaran: Dictionary = {} # id -> Vector2
var _state_jauh: Dictionary = {} # id -> "base" / "angkasa"
var _putaran_jauh: Dictionary = {} # id -> {rot, rot_visual}
var _lombong_jauh: Dictionary = {} # id -> {hidup, menyentuh, warna, warna_alur}
var _kapal_jauh: Dictionary = {} # id -> Node2D (kapal lombong cermin)
var _musuh: Dictionary = {} # id_server -> Node2D
var _musuh_sasaran: Dictionary = {} # id_server -> {pos, rot, hp}
var _bekas_musuh: Node2D = null
var _meteorit: Dictionary = {} # id_server -> Node2D
var _meteorit_sasaran: Dictionary = {} # id_server -> {pos, rot, hp}
var _bekas_meteorit: Node2D = null
var _masa_hantar := 0.0

func _ready() -> void:
	NetworkManager.world_update.connect(_on_world_update)
	NetworkManager.dunia_update.connect(_on_dunia_update)
	NetworkManager.kesan_update.connect(_on_kesan_update)
	NetworkManager.musuh_update.connect(_on_musuh_update)
	NetworkManager.terputus.connect(_on_terputus)

func _physics_process(delta: float) -> void:
	_hantar_posisi_sendiri(delta)
	_gerakkan_pemain_jauh(delta)
	_gerakkan_meteorit(delta)
	_gerakkan_musuh(delta)

func _pemain_tempatan() -> Node2D:
	for p in get_tree().get_nodes_in_group("Player"):
		if p is Node2D and p.get_meta("local", false):
			return p
	return null

func _hantar_posisi_sendiri(delta: float) -> void:
	_masa_hantar += delta
	if _masa_hantar < JARAK_HANTAR:
		return
	_masa_hantar = 0.0
	var pemain := _pemain_tempatan()
	if pemain == null:
		return
	NetworkManager.send({
		"type": "pos",
		"x": pemain.global_position.x,
		"y": pemain.global_position.y,
		"rot": pemain.rotation,
		"rot_visual": _rotasi_visual(pemain),
		"state": _state_pemain(pemain),
		"lombong": _keadaan_lombong_sendiri(pemain),
	})

## Keadaan alat lombong pemain tempatan. Pemain di dalam kapal lombong
## memakai keadaan kapal itu; pemain berjalan kaki sentiasa tidak melombong.
func _keadaan_lombong_sendiri(pemain: Node2D) -> Dictionary:
	var kosong := {"hidup": false, "menyentuh": false, "warna": "", "warna_alur": ""}
	if not pemain.is_in_group("DalamKapal"):
		return kosong
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal) or kapal.get_meta("dari_server", false):
			continue
		if not kapal.has_method("keadaan_lombong"):
			continue
		if not kapal.has_method("dipandu") or not bool(kapal.call("dipandu")):
			continue
		var k = kapal.call("keadaan_lombong")
		if typeof(k) == TYPE_DICTIONARY:
			return k
	return kosong

## Rotasi sprite yang sedang kelihatan (SpriteBase di pangkalan, SpriteAngkasa
## di angkasa) supaya pemain lain nampak arah hadapan yang sama.
func _rotasi_visual(pemain: Node2D) -> float:
	if _state_pemain(pemain) == "angkasa":
		var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Node2D
		if angkasa != null and angkasa.visible:
			return angkasa.rotation
	var base := pemain.get_node_or_null("SpriteBase") as Node2D
	if base != null:
		return base.rotation
	return pemain.rotation

func _state_pemain(pemain: Node2D) -> String:
	var sm = pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa != null and str(semasa.name).to_lower().contains("angkasa"):
			return "angkasa"
	return "base"

func _gerakkan_pemain_jauh(delta: float) -> void:
	for id in _pemain_jauh.keys():
		var nod = _pemain_jauh[id]
		if not is_instance_valid(nod):
			continue
		var sasaran: Vector2 = _posisi_sasaran.get(id, nod.global_position)
		nod.global_position = nod.global_position.lerp(sasaran, minf(1.0, 15.0 * delta))
		_kemas_kini_state_jauh(id, nod)
		_putar_pemain_jauh(id, nod)
		_kemas_kini_lombong_jauh(id, nod)

func _on_world_update(players: Dictionary) -> void:
	var masih_ada := {}
	for kunci in players.keys():
		var id := str(kunci)
		if id == NetworkManager.user_id:
			continue
		masih_ada[id] = true
		var data = players[kunci]
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
		_state_jauh[id] = "angkasa" if str(data.get("state", "base")) == "angkasa" else "base"
		_putaran_jauh[id] = {
			"rot": float(data.get("rot", 0.0)),
			"rot_visual": float(data.get("rot_visual", float(data.get("rot", 0.0)))),
		}
		var l = data.get("lombong", {})
		_lombong_jauh[id] = l if typeof(l) == TYPE_DICTIONARY else {}
		# Pemain yang baru masuk: terus letak di posisi server (tiada lerp dari bucu).
		if not _pemain_jauh.has(id) or not is_instance_valid(_pemain_jauh[id]):
			_posisi_sasaran[id] = pos
			_spawn_pemain_jauh(id, pos)
		else:
			_posisi_sasaran[id] = pos
	for id in _pemain_jauh.keys():
		if not masih_ada.has(id):
			_buang_pemain_jauh(id)

func _spawn_pemain_jauh(id: String, pos: Vector2) -> void:
	var pemain := PLAYER_SCENE.instantiate() as Node2D
	pemain.name = "PemainJauh_%s" % id
	pemain.set_meta("local", false)
	pemain.set_meta("id_jauh", id)
	var ysort := get_parent().get_node_or_null("Y_Sort_Container")
	if ysort == null:
		ysort = get_parent()
	# Tambah ke pokok dahulu, kemudian set posisi global supaya tiada
	# pergerakan palsu dari (0,0) (bucu kiri skrin) ke lokasi server.
	pemain.position = Vector2.ZERO
	ysort.add_child(pemain)
	pemain.global_position = pos
	# Pemain jauh bukan pemain tempatan: jangan kongsi kumpulan Player.
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	var kamera := pemain.get_node_or_null("Camera2D")
	if kamera != null:
		kamera.queue_free()
	_pemain_jauh[id] = pemain
	_kemas_kini_state_jauh(id, pemain)
	_putar_pemain_jauh(id, pemain)
	_kemas_kini_lombong_jauh(id, pemain)

## Samakan state visual pemain jauh dengan state daripada server.
func _kemas_kini_state_jauh(id: String, nod: Node2D) -> void:
	var sm = nod.get_node_or_null("StateMachine")
	if sm == null:
		return
	var nama_state := "angkasa" if str(_state_jauh.get(id, "base")) == "angkasa" else "base"
	var nama_nod := "AngkasaState" if nama_state == "angkasa" else "BaseState"
	var semasa = sm.get("state_sekarang")
	if semasa == null or str(semasa.name) != nama_nod:
		var state_baru = sm.get_node_or_null(nama_nod)
		if state_baru != null:
			sm.call("tukar_state", state_baru)
	# Posisi pemain jauh diurus MultiplayerWorld; jangan biar fizik state
	# (terutama AngkasaState) tarik dia balik ke posisi spawn.
	sm.set_physics_process(false)

## Putar sprite pemain jauh ikut orientasi yang dihantar pemain asal.
func _putar_pemain_jauh(id: String, nod: Node2D) -> void:
	var r: Dictionary = _putaran_jauh.get(id, {})
	if r.is_empty():
		return
	var rot_visual: float = float(r.get("rot_visual", nod.rotation))
	nod.rotation = float(r.get("rot", nod.rotation))
	if _state_jauh.get(id, "base") == "angkasa":
		var angkasa := nod.get_node_or_null("SpriteAngkasa") as Node2D
		if angkasa != null:
			angkasa.rotation = rot_visual
	else:
		var base := nod.get_node_or_null("SpriteBase") as Node2D
		if base != null:
			base.rotation = rot_visual
		# BaseState memutar CollisionShape2D bersama sprite; samakan supaya
		# pemain jauh tidak nampak kaku pada satu arah.
		var kolider := nod.get_node_or_null("CollisionShape2D") as Node2D
		if kolider != null:
			kolider.rotation = rot_visual

# ==========================================================
# MUSUH (dimiliki server)
# ==========================================================
func _on_musuh_update(data: Dictionary) -> void:
	var senarai = data.get("musuh", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0" or wujud.has(id):
			continue
		wujud[id] = true
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var hp := int(item.get("hp", 1))
		_musuh_sasaran[id] = {"pos": pos, "rot": rot, "hp": hp}
		if not _musuh.has(id) or not is_instance_valid(_musuh[id]):
			_spawn_musuh(id, str(item.get("jenis", "husk")), pos, rot, hp)
		else:
			_kemas_kini_musuh(_musuh[id], hp)
	# Musuh yang tiada dalam senarai server sudah mati: buang dari klien.
	for id in _musuh.keys():
		if not wujud.has(id):
			_buang_musuh(id)

func _dapat_bekas_musuh() -> Node2D:
	if _bekas_musuh != null and is_instance_valid(_bekas_musuh):
		return _bekas_musuh
	var nod := Node2D.new()
	nod.name = "MusuhServer"
	get_parent().add_child(nod)
	_bekas_musuh = nod
	return nod

func _scene_musuh(jenis: String) -> PackedScene:
	if jenis.begins_with("lebah:"):
		var laluan := jenis.trim_prefix("lebah:")
		if ResourceLoader.exists(laluan):
			return load(laluan) as PackedScene
		return LEBAH_SCENE
	match jenis:
		"raider":
			return RAIDER_SCENE
		"boss":
			return BOSS_SCENE
		"lebah":
			return LEBAH_SCENE
		_:
			return HUSK_SCENE

func _spawn_musuh(id: String, jenis: String, pos: Vector2, rot: float, hp: int) -> void:
	var scene := _scene_musuh(jenis)
	if scene == null:
		return
	var musuh := scene.instantiate() as Node2D
	if musuh == null:
		return
	musuh.name = "MusuhServer_%s" % id
	musuh.set_meta("dari_server", true)
	musuh.set_meta("id_server", id)
	# Cermin visual sahaja: jangan biar AI, spawner atau serangan balas
	# tempatan menggerakkan musuh ini.
	_dapat_bekas_musuh().add_child(musuh)
	# Keluarkan dari kumpulan AI SELEPAS masuk pokok: skrip mob menambah
	# kumpulan itu dalam _ready().
	for kumpulan in ["enemy", "enemies", "Raider", "Lebah", "PengawalLebah", "Mayat"]:
		if musuh.is_in_group(kumpulan):
			musuh.remove_from_group(kumpulan)
	musuh.set_physics_process(false)
	musuh.set_process(false)
	musuh.global_position = pos
	musuh.global_rotation = rot
	_kemas_kini_musuh(musuh, hp)
	_musuh[id] = musuh

func _kemas_kini_musuh(nod, hp: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.get("hp") != null:
		nod.set("hp", hp)
	var hc: Node = nod.get_node_or_null("HealthComponent")
	if hc != null and hc.get("hp") != null:
		hc.set("hp", hp)

func _gerakkan_musuh(delta: float) -> void:
	for id in _musuh.keys():
		var nod = _musuh.get(id)
		if nod == null or not is_instance_valid(nod):
			continue
		var sasaran: Dictionary = _musuh_sasaran.get(id, {})
		if sasaran.is_empty():
			continue
		var laju := minf(1.0, 15.0 * delta)
		nod.global_position = nod.global_position.lerp(sasaran["pos"], laju)
		nod.global_rotation = lerp_angle(nod.global_rotation, float(sasaran["rot"]), laju)

func _buang_musuh(id: String) -> void:
	var nod = _musuh.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_musuh.erase(id)
	_musuh_sasaran.erase(id)

## Cermin kapal lombong pemain jauh: kapal muncul bila alat lombong hidup
## (pemain sedang memandu kapal), dan hilang bila pemain berhenti melombong.
func _kemas_kini_lombong_jauh(id: String, nod: Node2D) -> void:
	var l: Dictionary = _lombong_jauh.get(id, {})
	var hidup := bool(l.get("hidup", false))
	var menyentuh := bool(l.get("menyentuh", false))
	var warna := str(l.get("warna", ""))
	var warna_alur := str(l.get("warna_alur", ""))
	var kapal = _kapal_jauh.get(id)
	if not hidup:
		if kapal != null and is_instance_valid(kapal):
			kapal.queue_free()
		_kapal_jauh.erase(id)
		return
	if kapal == null or not is_instance_valid(kapal):
		kapal = KAPAL_LOMBONG_SCENE.instantiate() as Node2D
		if kapal == null:
			return
		kapal.name = "KapalJauh_%s" % id
		kapal.set_meta("dari_server", true)
		kapal.set_meta("id_jauh", id)
		var ysort := get_parent().get_node_or_null("Y_Sort_Container")
		if ysort == null:
			ysort = get_parent()
		ysort.add_child(kapal)
		_kapal_jauh[id] = kapal
	if kapal.has_method("set_keadaan_lombong"):
		kapal.call("set_keadaan_lombong", true, menyentuh, warna, warna_alur)
	# Kapal ikut posisi dan putaran pemain yang memandunya.
	kapal.global_position = nod.global_position
	var badan = kapal.get_node_or_null("Badan")
	if badan is Node2D:
		(badan as Node2D).rotation = nod.rotation

func _on_kesan_update(data: Dictionary) -> void:
	if str(data.get("kesan", "")) != "gate":
		return
	var id := str(data.get("id", ""))
	if id == "" or id == NetworkManager.user_id:
		return
	var pos_lama := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	var pos_baru := Vector2(float(data.get("nx", 0.0)), float(data.get("ny", 0.0)))
	_main_kesan_gate(pos_lama, false)
	_main_kesan_gate(pos_baru, true)
	var nod = _pemain_jauh.get(id)
	if nod == null or not is_instance_valid(nod):
		return
	_posisi_sasaran[id] = pos_baru
	nod.global_position = pos_baru
	_kelip_badan_jauh(nod)

func _main_kesan_gate(pada: Vector2, muncul: bool) -> void:
	var kesan := KESAN_TELEPORT.new() as Node2D
	if kesan == null:
		return
	kesan.muncul = muncul
	var induk := get_parent().get_node_or_null("Y_Sort_Container")
	if induk == null:
		induk = get_parent()
	induk.add_child(kesan)
	kesan.global_position = pada

func _kelip_badan_jauh(nod: Node2D) -> void:
	var asal: Color = nod.modulate
	nod.modulate = Color(2.0, 2.0, 2.0, 0.35)
	var tw := nod.create_tween()
	tw.tween_property(nod, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.12)
	tw.tween_property(nod, "modulate", asal, 0.2)

func _buang_pemain_jauh(id: String) -> void:
	var nod = _pemain_jauh.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_pemain_jauh.erase(id)
	_posisi_sasaran.erase(id)
	_state_jauh.erase(id)
	_putaran_jauh.erase(id)
	_lombong_jauh.erase(id)
	var kapal = _kapal_jauh.get(id)
	if kapal != null and is_instance_valid(kapal):
		kapal.queue_free()
	_kapal_jauh.erase(id)

func _on_dunia_update(data: Dictionary) -> void:
	var senarai = data.get("meteorit", [])
	if typeof(senarai) != TYPE_ARRAY:
		return
	var wujud := {}
	for item in senarai:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(int(item.get("id", 0)))
		if id == "0" or wujud.has(id):
			continue
		wujud[id] = true
		var pos := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		var rot := float(item.get("rot", 0.0))
		var hp := int(item.get("hp", 10))
		_meteorit_sasaran[id] = {"pos": pos, "rot": rot, "hp": hp}
		if not _meteorit.has(id) or not is_instance_valid(_meteorit[id]):
			_spawn_meteorit(id, pos, rot, hp)
		else:
			_kemas_kini_meteorit(_meteorit[id], hp)
	for id in _meteorit.keys():
		if not wujud.has(id):
			_buang_meteorit(id)

func _dapat_bekas_meteorit() -> Node2D:
	if _bekas_meteorit != null and is_instance_valid(_bekas_meteorit):
		return _bekas_meteorit
	var nod := Node2D.new()
	nod.name = "MeteoritServer"
	get_parent().add_child(nod)
	_bekas_meteorit = nod
	return nod

func _spawn_meteorit(id: String, pos: Vector2, rot: float, hp: int) -> void:
	var met := METEOR_SCENE.instantiate() as Node2D
	if met == null:
		return
	met.name = "MeteoritServer_%s" % id
	met.set_meta("dari_server", true)
	met.set_meta("id_server", id)
	met.position = pos
	met.rotation = rot
	_dapat_bekas_meteorit().add_child(met)
	met.global_position = pos
	# Cermin visual sahaja: alat perlombongan tempatan tidak boleh ubah
	# meteorit server sehingga sync tindakan pemain dibuat kemudian.
	if met.is_in_group("Meteorit"):
		met.remove_from_group("Meteorit")
	_kemas_kini_meteorit(met, hp)
	_meteorit[id] = met

func _kemas_kini_meteorit(nod, hp: int) -> void:
	if nod == null or not is_instance_valid(nod):
		return
	if nod.get("hp") == null:
		return
	nod.set("hp", hp)
	if nod.has_method("_kemas_kini_keretakan"):
		nod.call("_kemas_kini_keretakan")

func _gerakkan_meteorit(delta: float) -> void:
	for id in _meteorit.keys():
		var nod = _meteorit.get(id)
		if nod == null or not is_instance_valid(nod):
			continue
		var sasaran: Dictionary = _meteorit_sasaran.get(id, {})
		if sasaran.is_empty():
			continue
		var laju := minf(1.0, 15.0 * delta)
		nod.global_position = nod.global_position.lerp(sasaran["pos"], laju)
		nod.rotation = lerp_angle(nod.rotation, float(sasaran["rot"]), laju)

func _buang_meteorit(id: String) -> void:
	var nod = _meteorit.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_meteorit.erase(id)
	_meteorit_sasaran.erase(id)

func _on_terputus() -> void:
	for id in _pemain_jauh.keys():
		_buang_pemain_jauh(id)
	for id in _meteorit.keys():
		_buang_meteorit(id)
	for id in _musuh.keys():
		_buang_musuh(id)
	for id in _kapal_jauh.keys():
		var kapal = _kapal_jauh[id]
		if kapal != null and is_instance_valid(kapal):
			kapal.queue_free()
	_kapal_jauh.clear()
