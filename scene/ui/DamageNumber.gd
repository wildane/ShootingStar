class_name DamageNumber
extends Node2D

## Nombor damage yang terapung naik dan lesap di atas musuh.

const MASA_NAIK: float = 0.6
const JARAK_NAIK: float = 16.0
const SAIZ_FON: int = 10
const SAIZ_KOTAK: Vector2 = Vector2(30, 14)

const MASA_HP_KELIHATAN: float = 1.5
const MASA_HP_PUDAR: float = 0.35
const NAMA_NODE_HP: String = "DamageHpLabel"
## Ofset simpanan bila mob tiada sprite (cth nod ujian kosong).
const OFSET_HP: Vector2 = Vector2(0.0, -20.0)
## Jurang kecil antara kepala mob dengan bar HP.
const JARAK_BAR_ATAS: float = 3.0
## Saiz bar ikut lebar sprite mob, dibatasi supaya sentiasa kecil dan jelas.
const NISBAH_LEBAR_BAR: float = 0.9
const LEBAR_BAR_MIN: float = 38.0
const LEBAR_BAR_MAKS: float = 54.0
const NISBAH_TINGGI_BAR: float = 0.21
const TINGGI_BAR_MIN: float = 8.0
const TINGGI_BAR_MAKS: float = 11.0

var _ikut_musuh: Node2D = null

func _process(_delta: float) -> void:
	if _ikut_musuh == null:
		return
	if not is_instance_valid(_ikut_musuh):
		queue_free()
		return
	_kemas_kini_kedudukan()

## Letak penunjuk tepat di tengah atas kepala mob (ikut sprite semasa) dan
## kekalkan bar tegak serta sama saiz walaupun mob berputar, dibesarkan atau
## dicerminkan.
func _kemas_kini_kedudukan() -> void:
	if _ikut_musuh == null or not is_instance_valid(_ikut_musuh):
		return
	var kotak := kotak_sprite(_ikut_musuh)
	var pos: Vector2
	if kotak.size.x > 0.0 and kotak.size.y > 0.0:
		pos = Vector2(kotak.position.x + kotak.size.x * 0.5, kotak.position.y - JARAK_BAR_ATAS)
	else:
		pos = _ikut_musuh.global_position + OFSET_HP
	# Transform dunia tulen: tiada putaran, skala 1, walaupun mob berputar,
	# dibesarkan atau dicerminkan. Node tetap anak mob, jadi ia hilang bersama mob.
	global_transform = Transform2D(0.0, pos)

## Kotak sempadan dunia bagi semua sprite kelihatan di bawah nod mob.
## Kosong (saiz 0) bila mob tiada sprite.
static func kotak_sprite(musuh: Node) -> Rect2:
	if musuh == null or not is_instance_valid(musuh):
		return Rect2()
	var ada: bool = false
	var hasil := Rect2()
	var tindanan: Array[Node] = [musuh]
	while not tindanan.is_empty():
		var nod: Node = tindanan.pop_back()
		for anak in nod.get_children():
			if anak is CanvasItem and not (anak as CanvasItem).visible:
				continue
			var rect := Rect2()
			if anak is Sprite2D:
				rect = (anak as Sprite2D).get_rect()
			elif anak is AnimatedSprite2D:
				rect = (anak as AnimatedSprite2D).get_rect()
			if (anak is Sprite2D or anak is AnimatedSprite2D) and rect.size.x > 0.0 and rect.size.y > 0.0:
				var tf: Transform2D = (anak as Node2D).global_transform
				for titik in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
					var wp: Vector2 = tf * (titik as Vector2)
					if ada:
						hasil = hasil.expand(wp)
					else:
						hasil = Rect2(wp, Vector2.ZERO)
						ada = true
			tindanan.append(anak)
	return hasil

## Papar nombor damage pada posisi dunia (contoh: atas kepala musuh).
static func tunjuk(dari_node: Node, pos_dunia: Vector2, jumlah: float) -> void:
	if not is_instance_valid(dari_node):
		return

	var pokok := dari_node.get_tree()
	if pokok == null:
		return

	var induk: Node = pokok.current_scene
	if induk == null:
		induk = dari_node

	var teks := Label.new()
	var nilai: int = int(round(jumlah))
	teks.text = str(nilai) if nilai > 0 else "NO DAMAGE"

	var gaya := LabelSettings.new()
	gaya.font_size = SAIZ_FON
	gaya.font_color = Color(1.0, 0.93, 0.35, 1.0)
	gaya.outline_size = 3
	gaya.outline_color = Color(0.05, 0.02, 0.0, 1.0)
	teks.label_settings = gaya

	teks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	teks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	teks.size = SAIZ_KOTAK
	teks.position = -SAIZ_KOTAK * 0.5

	var nombor := DamageNumber.new()
	nombor.z_index = 100
	nombor.z_as_relative = false
	nombor.add_child(teks)
	induk.add_child(nombor)
	LapisanPanelUI.daftar_popup(nombor)

	# Posisi selepas masuk tree (global_position perlukan parent)
	nombor.global_position = pos_dunia + Vector2(randf_range(-5.0, 5.0), -10.0)

	var tw := nombor.create_tween()
	tw.set_parallel(true)
	tw.tween_property(nombor, "position", nombor.position + Vector2(0.0, -JARAK_NAIK), MASA_NAIK)
	tw.tween_property(nombor, "modulate", Color(1, 1, 1, 0), MASA_NAIK * 0.6).set_delay(MASA_NAIK * 0.4)
	tw.set_parallel(false)
	tw.tween_callback(nombor.queue_free)

## Papar/kemas kini label HP (contoh: 3/4) di atas musuh. Hilang jika tiada damage baharu.
## Buang bar HP serta-merta (contoh: mob mati).
static func buang_hp(musuh: Node) -> void:
	if musuh == null or not is_instance_valid(musuh):
		return
	var penunjuk: Node = musuh.get_node_or_null(NAMA_NODE_HP)
	if penunjuk == null or not is_instance_valid(penunjuk):
		return
	if penunjuk.has_meta("tween_hp"):
		var tw_lama = penunjuk.get_meta("tween_hp")
		if tw_lama is Tween and is_instance_valid(tw_lama):
			tw_lama.kill()
		penunjuk.remove_meta("tween_hp")
	penunjuk.queue_free()

static func tunjuk_hp(musuh: Node, hp_sekarang: int, hp_maks: int) -> void:
	if not is_instance_valid(musuh):
		return
	if hp_maks <= 0:
		return
	# Tunjuk 0 supaya pemain nampak HP habis sebelum mob mati (overkill).
	var hp_papar: int = maxi(hp_sekarang, 0)

	var penunjuk: DamageNumber = musuh.get_node_or_null(NAMA_NODE_HP)
	if penunjuk == null:
		penunjuk = DamageNumber.new()
		penunjuk.name = NAMA_NODE_HP
		penunjuk.z_index = 100
		penunjuk.z_as_relative = false

		# Bar HP bergaya sama dengan HUD player, anak kepada mob itu sendiri.
		# Saiz ikut lebar sprite mob (lebih kecil daripada bar lama 62x12).
		var kotak := kotak_sprite(musuh)
		var lebar_mob: float = kotak.size.x if kotak.size.x > 0.0 else HpBar.SAIZ_MUSUH.x / NISBAH_LEBAR_BAR
		var lebar_bar: float = clampf(lebar_mob * NISBAH_LEBAR_BAR, LEBAR_BAR_MIN, LEBAR_BAR_MAKS)
		var tinggi_bar: float = clampf(round(lebar_bar * NISBAH_TINGGI_BAR), TINGGI_BAR_MIN, TINGGI_BAR_MAKS)
		var saiz_bar := Vector2(lebar_bar, tinggi_bar)
		var fon: int = 6 if tinggi_bar >= 10.0 else 5
		var bar := HpBar.cipta(saiz_bar, fon)
		bar.name = "BarHp"
		# Penunjuk berada di titik atas kepala; bar duduk tepat di atasnya.
		bar.position = Vector2(-saiz_bar.x * 0.5, -saiz_bar.y)
		penunjuk.add_child(bar)

		musuh.add_child(penunjuk)
		LapisanPanelUI.daftar_popup(penunjuk)

	penunjuk._ikut_musuh = musuh as Node2D
	# Pastikan bar ikut mob, duduk atas kepala dan kekal tegak
	penunjuk._kemas_kini_kedudukan()

	var bar_hp: HpBar = penunjuk.get_node_or_null("BarHp")
	if bar_hp:
		bar_hp.tetapkan(float(hp_papar) / float(hp_maks), "%d/%d" % [hp_papar, hp_maks])
	penunjuk.modulate = Color(1, 1, 1, 1)
	LapisanPanelUI.papar(penunjuk, true)

	# Reset pemasa hilang: tween lama dibuang, tween baru bermula
	if penunjuk.has_meta("tween_hp"):
		var tw_lama = penunjuk.get_meta("tween_hp")
		if tw_lama is Tween and is_instance_valid(tw_lama):
			tw_lama.kill()

	var tw := penunjuk.create_tween()
	tw.tween_interval(MASA_HP_KELIHATAN)
	tw.tween_property(penunjuk, "modulate", Color(1, 1, 1, 0), MASA_HP_PUDAR)
	tw.tween_callback(func():
		if is_instance_valid(penunjuk):
			LapisanPanelUI.papar(penunjuk, false)
	)
	penunjuk.set_meta("tween_hp", tw)
