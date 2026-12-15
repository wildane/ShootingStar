extends Node

## Sinkron multiplayer dalam level:
## - Hantar posisi pemain tempatan ke server.
## - Papar pemain lain sebagai nod Astro2 tanpa kamera dan tanpa kawalan.
## - Papar meteorit dan objek dunia lain daripada snapshot server.

const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const METEOR_SCENE := preload("res://scene/meteorite/meteoritecluster.tscn")
const JARAK_HANTAR := 0.05

var _pemain_jauh: Dictionary = {} # id -> Node2D
var _posisi_sasaran: Dictionary = {} # id -> Vector2
var _meteorit: Dictionary = {} # id_server -> Node2D
var _meteorit_sasaran: Dictionary = {} # id_server -> {pos, rot, hp}
var _bekas_meteorit: Node2D = null
var _masa_hantar := 0.0

func _ready() -> void:
	NetworkManager.world_update.connect(_on_world_update)
	NetworkManager.dunia_update.connect(_on_dunia_update)
	NetworkManager.terputus.connect(_on_terputus)

func _physics_process(delta: float) -> void:
	_hantar_posisi_sendiri(delta)
	_gerakkan_pemain_jauh(delta)
	_gerakkan_meteorit(delta)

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
	NetworkManager.send({"type": "pos", "x": pemain.global_position.x, "y": pemain.global_position.y})

func _gerakkan_pemain_jauh(delta: float) -> void:
	for id in _pemain_jauh.keys():
		var nod = _pemain_jauh[id]
		if not is_instance_valid(nod):
			continue
		var sasaran: Vector2 = _posisi_sasaran.get(id, nod.global_position)
		nod.global_position = nod.global_position.lerp(sasaran, minf(1.0, 15.0 * delta))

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
		_posisi_sasaran[id] = pos
		if not _pemain_jauh.has(id):
			_spawn_pemain_jauh(id, pos)
	for id in _pemain_jauh.keys():
		if not masih_ada.has(id):
			_buang_pemain_jauh(id)

func _spawn_pemain_jauh(id: String, pos: Vector2) -> void:
	var pemain := PLAYER_SCENE.instantiate() as Node2D
	pemain.name = "PemainJauh_%s" % id
	pemain.set_meta("local", false)
	pemain.set_meta("id_jauh", id)
	pemain.position = pos
	var ysort := get_parent().get_node_or_null("Y_Sort_Container")
	if ysort == null:
		ysort = get_parent()
	ysort.add_child(pemain)
	# Pemain jauh bukan pemain tempatan: jangan kongsi kumpulan Player.
	if pemain.is_in_group("Player"):
		pemain.remove_from_group("Player")
	var kamera := pemain.get_node_or_null("Camera2D")
	if kamera != null:
		kamera.queue_free()
	_pemain_jauh[id] = pemain

func _buang_pemain_jauh(id: String) -> void:
	var nod = _pemain_jauh.get(id)
	if nod != null and is_instance_valid(nod):
		nod.queue_free()
	_pemain_jauh.erase(id)
	_posisi_sasaran.erase(id)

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
