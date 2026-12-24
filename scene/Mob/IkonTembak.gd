class_name IkonTembak
extends CanvasLayer

## Ikon tembak untuk mob NEUTRAL.
##
## Satu ikon bulat muncul di atas setiap mob neutral yang berada dalam jarak
## tembakan pemain. Ikon ini anak kepada mob itu sendiri (sama seperti bar
## HP), diletak di atas bar HP dan dikemas kini setiap bingkai supaya kekal
## tegak dan bersaiz sama. Tekan ikon = mob itu bertukar jadi AGGRESSIVE dan
## senjata automatik mula menembaknya.
##
## Ikon hanya untuk mob neutral yang masih hidup. Ikon hilang bila mob jadi
## aggressive, keluar jarak, atau mati. Satu ikon sahaja bagi setiap mob, dan
## ikon disusun supaya tidak bertindih bila banyak mob berdekatan.

## Butang ikon papan sasaran. Ia mengendalikan sentuhan sendiri (bukan
## _gui_input) supaya jari kedua masih boleh menekan ikon semasa jari lain
## memandu.
##
## Gambar dipaparkan kecil (36 px) tetapi kotak sentuh 44 px, supaya senang
## ditekan dengan jari.
class IkonBulat extends Control:
	signal ditekan

	const TEKSTUR: Texture2D = preload("res://assets/ui/ikon_tembak.png")
	## Saiz gambar yang dipaparkan (px).
	const SAIZ_GAMBAR: float = 36.0
	## Saiz kotak sentuh (px). Mesti sekurang-kurangnya 44 px.
	const SAIZ_SENTUH: float = 44.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(SAIZ_SENTUH, SAIZ_SENTUH)
		custom_minimum_size = size
		pivot_offset = size * 0.5

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			return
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
		# Ikon kini anak mob dalam ruang dunia: tukar rect ikon ke ruang skrin
		# dengan transform kanvas (kamera) sebelum uji sentuhan.
		var tf: Transform2D = get_viewport().get_canvas_transform() * get_global_transform()
		var rect: Rect2 = tf * Rect2(Vector2.ZERO, size)
		if rect.has_point(pos):
			# Telan input ini supaya tekan pada ikon tidak dianggap tekan tanah
			# (gerak klik) atau sentuhan pada mob di belakangnya.
			get_viewport().set_input_as_handled()
			ditekan.emit()

	func _draw() -> void:
		# Ikon papan sasaran (tiga bulatan merah + crosshair) dari PNG.
		# Ia diletak di tengah kotak sentuh supaya jari tetap selesa.
		var saiz_gambar := Vector2(SAIZ_GAMBAR, SAIZ_GAMBAR)
		var rect := Rect2((size - saiz_gambar) * 0.5, saiz_gambar)
		draw_texture_rect(TEKSTUR, rect, false)


## Jurang kecil antara bar HP mob dengan kotak ikon tembak (px dunia).
const JARAK_BAR_IKON: float = 2.0
## Kedudukan ikon dari mob bila mob tiada sprite (px dunia).
const OFSET_TANPA_SPRITE: Vector2 = Vector2(0.0, -53.0)
## Jarak ikon dari tempat asal bila ikon merebut tempat yang sama.
## Nilainya dalam gandaan saiz kotak sentuh ikon.
const LANGKAH_SISI: float = 1.0

var _ikon: Dictionary = {}  # id instance mob -> IkonBulat
var _senjata: Dictionary = {}  # id instance mob -> senjata aktif yang boleh tembak

func _ready() -> void:
	layer = 12

func _process(_delta: float) -> void:
	# HUD disembunyikan (cth panel inventori dibuka): buang ikon sementara.
	if not visible:
		_bersihkan({})
		return
	var pusat: Node2D = SasaranPemain.cari(get_tree())
	if pusat == null:
		_bersihkan({})
		return

	var calon: Array = []
	var dilihat := {}
	# Singleplayer: mob dalam kumpulan "enemy". Multiplayer: cermin server dalam
	# "enemy_mp" (keadaan jenis/keadaan datang daripada snapshot server).
	for nama_kumpulan in ["enemy", "enemy_mp"]:
		for nod in get_tree().get_nodes_in_group(nama_kumpulan):
			var mob := nod as Node2D
			if mob == null or not is_instance_valid(mob) or mob.is_queued_for_deletion():
				continue
			var id_mob: int = mob.get_instance_id()
			if dilihat.has(id_mob):
				continue
			dilihat[id_mob] = true
			if not _mob_hidup(mob):
				continue
			if JenisMob.jenis_nod(mob) != JenisMob.Jenis.NEUTRAL:
				continue
			var jarak: float = mob.global_position.distance_to(pusat.global_position)
			if jarak > JenisMob.JARAK_IKON:
				continue
			# Ikon hanya keluar kalau ada SEKURANG-KURANGNYA SATU senjata aktif
			# (dron yang dipakai atau rail gun kapal yang dihidupkan) yang boleh
			# menembak mob ini. Garis pandang guna ray senjata itu sendiri.
			var senjata: Node = _senjata_untuk(mob)
			if senjata == null:
				continue
			calon.append({"mob": mob, "jarak": jarak, "senjata": senjata})

	# Mob paling dekat dapat tempat pertama, jadi ikon yang bertindih
	# dibuang mengikut keutamaan jarak.
	calon.sort_custom(func(a, b): return float(a["jarak"]) < float(b["jarak"]))

	var kekal: Dictionary = {}
	var petak: Array[Rect2] = []
	var skrin: Rect2 = get_viewport().get_visible_rect()
	var tf_kanvas: Transform2D = get_viewport().get_canvas_transform()
	for item in calon:
		var mob: Node2D = item["mob"]
		# Ikon ialah anak mob dalam ruang dunia. Kira titik atas kepala (di atas
		# bar HP) dahulu, kemudian tukar ke ruang skrin untuk semakan kamera.
		var pusat_ikon: Vector2 = _pusat_ikon(mob)
		var asas: Vector2 = tf_kanvas * pusat_ikon
		if not skrin.has_point(asas):
			continue
		var tempat: Dictionary = _cari_tempat(pusat_ikon, petak)
		if tempat.is_empty():
			continue
		var id: int = mob.get_instance_id()
		var butang: Control = _dapat_ikon(id, mob)
		# Transform dunia tulen pada jangkar: tiada putaran, skala 1, saiz ikon
		# kekal walaupun mob berputar, dibesarkan atau dicerminkan.
		var jangkar := butang.get_parent() as Node2D
		if jangkar != null:
			jangkar.global_transform = Transform2D(0.0, (tempat["rect"] as Rect2).position)
		butang.visible = true
		_senjata[id] = item["senjata"]
		petak.append(tempat["rect"])
		kekal[id] = true

	_bersihkan(kekal)

## Titik tengah ikon tembak dalam ruang dunia: tepat di atas bar HP mob,
## di tengah mendatar ikut sprite mob.
func _pusat_ikon(mob: Node2D) -> Vector2:
	var saiz := Vector2(IkonBulat.SAIZ_SENTUH, IkonBulat.SAIZ_SENTUH)
	var kotak: Rect2 = DamageNumber.kotak_sprite(mob)
	if kotak.size.x > 0.0 and kotak.size.y > 0.0:
		var tinggi_bar: float = _tinggi_bar(mob, kotak.size.x)
		var tengah_x: float = kotak.position.x + kotak.size.x * 0.5
		var atas_bar: float = kotak.position.y - DamageNumber.JARAK_BAR_ATAS - tinggi_bar
		return Vector2(tengah_x, atas_bar - JARAK_BAR_IKON - saiz.y * 0.5)
	return mob.global_position + OFSET_TANPA_SPRITE

## Tinggi bar HP mob semasa. Guna bar sebenar jika sudah wujud; jika belum,
## kira dengan formula yang sama seperti DamageNumber supaya ikon tidak
## melompat bila bar HP muncul kemudian.
func _tinggi_bar(mob: Node, lebar_sprite: float) -> float:
	var bar: Node = mob.get_node_or_null("DamageHpLabel/BarHp")
	if bar is HpBar and is_instance_valid(bar):
		return (bar as HpBar).saiz_bar.y
	var lebar_bar: float = clampf(lebar_sprite * DamageNumber.NISBAH_LEBAR_BAR,
		DamageNumber.LEBAR_BAR_MIN, DamageNumber.LEBAR_BAR_MAKS)
	return clampf(round(lebar_bar * DamageNumber.NISBAH_TINGGI_BAR),
		DamageNumber.TINGGI_BAR_MIN, DamageNumber.TINGGI_BAR_MAKS)

## Senjata AKTIF pertama yang boleh menembak mob ini, atau null.
##
## Yang dikira aktif:
##   - dron yang sedang dipakai (nod dalam kumpulan "Drone", kelihatan dan
##     pemain masih hidup),
##   - kapal yang sedang dipandu dan rail gun-nya dihidupkan.
## Dron dalam inventori (tiada nod) dan rail gun yang dimatikan tidak dikira.
## Garis pandang disemak oleh ray senjata itu sendiri (boleh_sasar), bukan
## ray tambahan di sini.
func _senjata_untuk(mob: Node2D) -> Node:
	for dron in get_tree().get_nodes_in_group("Drone"):
		if not is_instance_valid(dron):
			continue
		if dron.has_method("boleh_sasar") and bool(dron.call("boleh_sasar", mob)):
			return dron
	for kapal in get_tree().get_nodes_in_group("Spaceship"):
		if not is_instance_valid(kapal):
			continue
		if kapal.has_method("boleh_sasar") and bool(kapal.call("boleh_sasar", mob)):
			return kapal
	return null


## Cari tempat kosong untuk satu ikon dalam ruang dunia. Pulang {} kalau
## semua tempat bertindih.
func _cari_tempat(pusat_ikon: Vector2, petak: Array[Rect2]) -> Dictionary:
	var saiz := Vector2(IkonBulat.SAIZ_SENTUH, IkonBulat.SAIZ_SENTUH)
	# `pusat_ikon` ialah titik tengah ikon; position ialah bucu kiri atas kotak.
	var pos_asas: Vector2 = pusat_ikon - saiz * 0.5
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

func _dapat_ikon(id: int, mob: Node2D) -> Control:
	if _ikon.has(id) and is_instance_valid(_ikon[id]) and not (_ikon[id] as Node).is_queued_for_deletion():
		return _ikon[id]
	# Jangkar Node2D sebagai anak mob (ikut mob bergerak dan hilang bersama
	# mob); ikon Control duduk di dalamnya supaya boleh diletak tegak dengan
	# transform dunia tulen.
	var jangkar := Node2D.new()
	jangkar.name = "IkonTembakJangkar"
	jangkar.z_index = 100
	jangkar.z_as_relative = false
	mob.add_child(jangkar)
	var butang := IkonBulat.new()
	butang.name = "IkonTembakBulat"
	butang.ditekan.connect(_tekan.bind(id))
	jangkar.add_child(butang)
	_ikon[id] = butang
	return butang

## Pemain tekan ikon: lepaskan SATU tembakan daripada senjata aktif yang
## mengesan mob ini. Mob TIDAK ditukar jadi aggressive di sini.
## Kalau peluru kena, mob cedera dan jadi aggressive sendiri.
## Kalau peluru tidak kena, mob kekal neutral dan ikon keluar semula.
func _tekan(id: int) -> void:
	var mob: Node = instance_from_id(id)
	if mob == null or not is_instance_valid(mob) or not (mob is Node2D):
		return
	var senjata: Node = _senjata.get(id)
	if senjata == null or not is_instance_valid(senjata):
		return
	if not senjata.has_method("tembak_ke"):
		return
	if not bool(senjata.call("tembak_ke", mob)):
		# Tenaga habis, senjata bertenang atau tiada garis pandang: tiada
		# tembakan. Ikon kekal supaya pemain boleh cuba lagi.
		return

## Buang ikon yang mobnya sudah tiada, sudah aggressive, sudah mati atau
## keluar jarak.
func _bersihkan(kekal: Dictionary) -> void:
	for id in _ikon.keys():
		if kekal.has(id):
			continue
		_buang_ikon(id)
		_ikon.erase(id)
		_senjata.erase(id)

## Buang ikon beserta jangkar Node2D-nya (anak mob) supaya tiada jangkar kosong
## tertinggal pada mob.
func _buang_ikon(id: int) -> void:
	var butang = _ikon.get(id)
	if not is_instance_valid(butang):
		return
	var jangkar: Node = butang.get_parent()
	if jangkar != null and jangkar != self and jangkar.name == "IkonTembakJangkar":
		jangkar.queue_free()
	else:
		butang.queue_free()

## Mob masih hidup dan masih boleh ditembak?
func _mob_hidup(mob: Node) -> bool:
	if mob.get("is_dying") == true or mob.get("sedang_mati") == true:
		return false
	var hc: Node = mob.get_node_or_null("HealthComponent")
	if hc != null and ("is_dead" in hc) and bool(hc.is_dead):
		return false
	return true
