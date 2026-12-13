class_name IkonTembak
extends CanvasLayer

## Ikon tembak untuk mob NEUTRAL.
##
## Satu ikon bulat muncul di atas setiap mob neutral yang berada dalam jarak
## tembakan pemain. Ikon ini Control dalam CanvasLayer, jadi ia sentiasa
## menghadap kamera dan tidak berpusing bersama dunia. Tekan ikon = mob itu
## bertukar jadi AGGRESSIVE dan senjata automatik mula menembaknya.
##
## Ikon hanya untuk mob neutral yang masih hidup. Ikon hilang bila mob jadi
## aggressive, keluar jarak, atau mati. Satu ikon sahaja bagi setiap mob, dan
## ikon disusun supaya tidak bertindih bila banyak mob berdekatan.

## Butang bulat kecil. Ia mengendalikan sentuhan sendiri (bukan _gui_input)
## supaya jari kedua masih boleh menekan ikon semasa jari lain memandu.
class IkonBulat extends Control:
	signal ditekan

	var _masa: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(JenisMob.SAIZ_IKON, JenisMob.SAIZ_IKON)
		custom_minimum_size = size
		pivot_offset = size * 0.5
		set_process(true)

	func _process(delta: float) -> void:
		_masa += delta
		queue_redraw()

	func _input(event: InputEvent) -> void:
		var pos := Vector2.ZERO
		if event is InputEventScreenTouch:
			if not event.pressed or event.canceled:
				return
			pos = event.position
		elif event is InputEventMouseButton:
			if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
				return
			pos = event.position
		else:
			return
		if get_global_rect().has_point(pos):
			# Telan input ini supaya tekan pada ikon tidak dianggap tekan tanah
			# (gerak klik) atau sentuhan pada mob di belakangnya.
			get_viewport().set_input_as_handled()
			ditekan.emit()

	func _draw() -> void:
		var pusat: Vector2 = size * 0.5
		var jejari: float = minf(size.x, size.y) * 0.5 - 2.0
		# Gegelang berdenyut sedikit supaya mata tertarik.
		var nadi: float = 1.0 + 0.06 * sin(_masa * 5.0)
		draw_circle(pusat, jejari * nadi, Color(0.86, 0.12, 0.16, 0.92))
		draw_arc(pusat, jejari * nadi, 0.0, TAU, 28, Color(1, 1, 1, 0.95), 2.0)
		# Silang sasaran.
		draw_line(pusat + Vector2(-jejari * 0.45, 0.0), pusat + Vector2(jejari * 0.45, 0.0),
			Color(1, 1, 1, 0.95), 2.0)
		draw_line(pusat + Vector2(0.0, -jejari * 0.45), pusat + Vector2(0.0, jejari * 0.45),
			Color(1, 1, 1, 0.95), 2.0)
		draw_circle(pusat, jejari * 0.18, Color(1, 1, 1, 0.95))


## Jarak ikon di atas kepala mob (px skrin).
const JARAK_ATAS: float = 26.0
## Layer yang menghalang garis pandang ikon. Nilai bit: layer 2 (dinding
## factory dan dinding dunia) = 2, layer 4 (alam sekitar/meteorit) = 8.
const MASK_PENGHALANG: int = 2 | 8
## Jarak ikon dari kepala mob bila ikon merebut tempat yang sama.
const LANGKAH_SISI: float = 1.0

var _ikon: Dictionary = {}  # id instance mob -> IkonBulat

func _ready() -> void:
	layer = 12

func _process(_delta: float) -> void:
	var pusat: Node2D = SasaranPemain.cari(get_tree())
	if pusat == null:
		_bersihkan({})
		return

	var calon: Array = []
	for nod in get_tree().get_nodes_in_group("enemy"):
		var mob := nod as Node2D
		if mob == null or not is_instance_valid(mob) or mob.is_queued_for_deletion():
			continue
		if not _mob_hidup(mob):
			continue
		if JenisMob.jenis_nod(mob) != JenisMob.Jenis.NEUTRAL:
			continue
		var jarak: float = mob.global_position.distance_to(pusat.global_position)
		if jarak > JenisMob.JARAK_IKON:
			continue
		# Ikon hanya keluar kalau ada garis pandang yang jelas dari sekurang-
		# kurangnya satu senjata (dron, turret atau kapal yang dipandu).
		if not _ada_garis_pandang(mob):
			continue
		calon.append({"mob": mob, "jarak": jarak})

	# Mob paling dekat dapat tempat pertama, jadi ikon yang bertindih
	# dibuang mengikut keutamaan jarak.
	calon.sort_custom(func(a, b): return float(a["jarak"]) < float(b["jarak"]))

	var kekal: Dictionary = {}
	var petak: Array[Rect2] = []
	var skrin: Rect2 = get_viewport().get_visible_rect()
	for item in calon:
		var mob: Node2D = item["mob"]
		var asas: Vector2 = mob.get_global_transform_with_canvas().origin
		if not skrin.has_point(asas):
			continue
		var tempat: Dictionary = _cari_tempat(asas, petak)
		if tempat.is_empty():
			continue
		var id: int = mob.get_instance_id()
		var butang: Control = _dapat_ikon(id)
		butang.position = (tempat["rect"] as Rect2).position
		butang.visible = true
		petak.append(tempat["rect"])
		kekal[id] = true

	_bersihkan(kekal)

## Ada garis pandang yang jelas dari mana-mana senjata ke mob? Ray yang
## terkena dinding (layer 2) atau alam sekitar/meteorit (layer 4) bermakna
## mob itu terlindung, jadi tiada ikon.
func _ada_garis_pandang(mob: Node2D) -> bool:
	var dunia := get_viewport().world_2d
	if dunia == null:
		return true
	var ruang := dunia.direct_space_state
	if ruang == null:
		return true

	var asal: Array[Dictionary] = []
	# Kapal yang dipandu (rail gun kapal).
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not (kapal is CollisionObject2D) or not is_instance_valid(kapal):
			continue
		if not kapal.has_method("dipandu") or not bool(kapal.call("dipandu")):
			continue
		asal.append({"pos": (kapal as Node2D).global_position,
			"rid": (kapal as CollisionObject2D).get_rid()})
	# Dron yang menempel pada pemain.
	for dron in get_tree().get_nodes_in_group("Drone"):
		if not (dron is Node2D) or not is_instance_valid(dron):
			continue
		var rid_dron := RID()
		if dron is CollisionObject2D:
			rid_dron = (dron as CollisionObject2D).get_rid()
		asal.append({"pos": (dron as Node2D).global_position, "rid": rid_dron})
	# Turret yang memang boleh menembak mob ini (dalam jarak tembaknya).
	for turret in get_tree().get_nodes_in_group("Turret"):
		if not (turret is Node2D) or not is_instance_valid(turret):
			continue
		var julat: float = float(turret.get("jarak_tembak")) if "jarak_tembak" in turret else 0.0
		if julat <= 0.0:
			continue
		if (turret as Node2D).global_position.distance_to(mob.global_position) > julat:
			continue
		var rid_turret := RID()
		if turret is CollisionObject2D:
			rid_turret = (turret as CollisionObject2D).get_rid()
		asal.append({"pos": (turret as Node2D).global_position, "rid": rid_turret})
	# Tiada senjata khusus: guna posisi pemain (dron berlegar dekat pemain).
	if asal.is_empty():
		var pusat: Node2D = SasaranPemain.cari(get_tree())
		if pusat == null:
			return false
		asal.append({"pos": pusat.global_position, "rid": RID()})

	var rid_mob := RID()
	if mob is CollisionObject2D:
		rid_mob = (mob as CollisionObject2D).get_rid()

	for item in asal:
		var kecuali: Array[RID] = []
		var rid_senjata: RID = item["rid"]
		if rid_senjata.is_valid():
			kecuali.append(rid_senjata)
		# Jangan biar badan mob itu sendiri dianggap penghalang pertama.
		if rid_mob.is_valid():
			kecuali.append(rid_mob)
		var query := PhysicsRayQueryParameters2D.create(
			item["pos"], mob.global_position, MASK_PENGHALANG, kecuali)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		if ruang.intersect_ray(query).is_empty():
			return true
	return false


## Cari tempat kosong untuk satu ikon. Pulang {} kalau semua tempat bertindih.
func _cari_tempat(asas: Vector2, petak: Array[Rect2]) -> Dictionary:
	var saiz := Vector2(JenisMob.SAIZ_IKON, JenisMob.SAIZ_IKON)
	var pos_asas: Vector2 = asas + Vector2(-saiz.x * 0.5, -JARAK_ATAS - saiz.y)
	var calon: Array[Vector2] = [
		pos_asas,
		pos_asas + Vector2(-saiz.x * LANGKAH_SISI, 0.0),
		pos_asas + Vector2(saiz.x * LANGKAH_SISI, 0.0),
		pos_asas + Vector2(0.0, -saiz.y * LANGKAH_SISI),
	]
	for pos in calon:
		var rect := Rect2(pos, saiz)
		var bertindih: bool = false
		for lain in petak:
			if lain.intersects(rect.grow(2.0)):
				bertindih = true
				break
		if not bertindih:
			return {"rect": rect}
	return {}

func _dapat_ikon(id: int) -> Control:
	if _ikon.has(id) and is_instance_valid(_ikon[id]):
		return _ikon[id]
	var butang := IkonBulat.new()
	butang.ditekan.connect(_tekan.bind(id))
	add_child(butang)
	_ikon[id] = butang
	return butang

## Pemain tekan ikon: mob neutral terus jadi aggressive dan senjata automatik
## mula menembaknya.
func _tekan(id: int) -> void:
	var mob: Node = instance_from_id(id)
	if mob == null or not is_instance_valid(mob):
		return
	if mob.has_method("jadi_aggressive"):
		mob.call("jadi_aggressive")
	elif "jenis" in mob:
		mob.set("jenis", JenisMob.Jenis.AGGRESSIVE)
	if _ikon.has(id) and is_instance_valid(_ikon[id]):
		_ikon[id].visible = false

## Buang ikon yang mobnya sudah tiada, sudah aggressive, sudah mati atau
## keluar jarak.
func _bersihkan(kekal: Dictionary) -> void:
	for id in _ikon.keys():
		if kekal.has(id):
			continue
		var butang = _ikon[id]
		if is_instance_valid(butang):
			butang.queue_free()
		_ikon.erase(id)

## Mob masih hidup dan masih boleh ditembak?
func _mob_hidup(mob: Node) -> bool:
	if mob.get("is_dying") == true or mob.get("sedang_mati") == true:
		return false
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and ("is_dead" in hc) and bool(hc.is_dead):
		return false
	return true
