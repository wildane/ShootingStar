extends Node2D

## Visual set Aurora pada pemain. Satu lapisan untuk setiap bahagian yang
## dipakai sahaja (satu per satu): Body = bahu kiri/kanan, Head = helmet penuh,
## Leg = kasut kiri/kanan, Backpack = backpack. Bahagian lain tidak ditukar.
## Hand/glove (68x174) ialah aset tangan, bukan lapisan badan: ia dilukis pada
## tangan animasi perlombongan (SpriteLombong) dan harvest (SpriteAlat).
##
## Lapisan disalin transform sprite pemain yang sedang kelihatan
## (SpriteAngkasa di angkasa, SpriteBase di pangkalan). Kanvas Aurora
## (1616x1584) dipetakan ke bingkai sprite 400x450 / 400x330.
## Dikawal oleh EquipAurora.set_mask() dan dikongsi SP/MP.

const TEKSTUR_BAHU_KIRI: Texture2D = preload("res://assets/aurora/aurora_shoulder_left.png")
const TEKSTUR_BAHU_KANAN: Texture2D = preload("res://assets/aurora/aurora_shoulder_right.png")
const TEKSTUR_HELMET: Texture2D = preload("res://assets/aurora/aurora_helmet.png")
const TEKSTUR_KASUT_KIRI: Texture2D = preload("res://assets/aurora/aurora_shoe_left.png")
const TEKSTUR_KASUT_KANAN: Texture2D = preload("res://assets/aurora/aurora_shoe_right.png")
const TEKSTUR_BACKPACK: Texture2D = preload("res://assets/aurora/aurora_backpack.png")
const TEKSTUR_SARUNG_TANGAN: Texture2D = preload("res://assets/aurora/aurora_glove.png")

## Bit slot (sama dengan EquipAurora.bit_slot; salinan tempatan elak rujukan bulat).
const BIT_SLOT: Dictionary = {
	"body": 1,
	"head": 2,
	"leg": 4,
	"hand": 8,
	"backpack": 16,
}

## Lapisan badan ikut slot (Hand tiada lapisan badan).
const LAPISAN: Dictionary = {
	"body": [TEKSTUR_BAHU_KIRI, TEKSTUR_BAHU_KANAN],
	"head": [TEKSTUR_HELMET],
	"leg": [TEKSTUR_KASUT_KIRI, TEKSTUR_KASUT_KANAN],
	"backpack": [TEKSTUR_BACKPACK],
}

## Konten Aurora dalam kanvas 1616x1584 (bbox alpha aset).
const KANVAS_KIRI: float = 90.0
const KANVAS_ATAS: float = 190.0
const KANVAS_LEBAR: float = 1438.0
const KANVAS_TINGGI: float = 1292.0

## SpriteAngkasa (hadap atas): bingkai 400x450, konten (20,44)-(381,370).
const ANGKASA_W: float = 400.0
const ANGKASA_H: float = 450.0
const ANGKASA_KONTEN_X: float = 20.0
const ANGKASA_KONTEN_Y: float = 44.0
const ANGKASA_KONTEN_W: float = 361.0
const ANGKASA_KONTEN_H: float = 326.0

## SpriteBase (hadap bawah): SpriteAngkasa diputar 180 darjah dan digeser
## -120.5 px pada paksi Y ke bingkai 400x330 (dari ukuran aset asal).
const BASE_W: float = 400.0
const BASE_H: float = 330.0
const BASE_ANJAK_Y: float = 120.5

## Sarung tangan pada animasi lombong (td_sheet_atas, sel 160x192, 6 frame).
## Titik tengah tangan kanan (px sel) dan skala relatif kepada sel.
const LOMBONG_SEL_W: float = 160.0
const LOMBONG_SEL_H: float = 192.0
const LOMBONG_SKALA: float = 0.25
const LOMBONG_TANGAN: Array = [
	Vector2(118.5, 64.5), Vector2(117.5, 65.5), Vector2(120.5, 63.5),
	Vector2(118.0, 63.0), Vector2(120.5, 63.5), Vector2(117.5, 65.5),
]

## Sarung tangan pada animasi harvest (pickaxe_swing_*, bingkai 400x620).
const HARVEST_SEL_W: float = 400.0
const HARVEST_SEL_H: float = 620.0
const HARVEST_SKALA: float = 1.12
const HARVEST_TANGAN: Vector2 = Vector2(72.0, 395.0)

## Titik tengah konten sarung tangan dalam kanvas 68x174.
const SARUNG_TENGAH: Vector2 = Vector2(35.0, 138.5)

## Bit semua lapisan badan Aurora (Body + Head + Leg + Backpack). Bila
## lengkap, sprite astronaut asal disembunyikan supaya tiada ghost di bawah.
const BIT_BADAN_LENGKAP: int = 1 | 2 | 4 | 16

var _mask: int = 0
var _lapisan: Array = [] # [{slot, bit, sprite}]
var _glove_lombong: Sprite2D = null
var _glove_harvest: Sprite2D = null
var _sumber_disembunyi: Array = [] # nama sprite asal yang disembunyikan Aurora

func _ready() -> void:
	z_index = 1
	# Jalankan selepas sprite/state/MP mengemas kini visibility supaya sprite
	# asal tidak sempat muncul di bawah set Aurora pada bingkai yang sama.
	process_priority = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for slot in LAPISAN.keys():
		var bit: int = int(BIT_SLOT.get(str(slot), 0))
		for tekstur in LAPISAN[slot]:
			var lapisan := Sprite2D.new()
			lapisan.name = "Aurora_%s_%d" % [str(slot), _lapisan.size()]
			lapisan.texture = tekstur
			lapisan.centered = false
			lapisan.visible = false
			lapisan.z_index = 1
			add_child(lapisan)
			_lapisan.append({"slot": str(slot), "bit": bit, "sprite": lapisan})
	_sedia_sarung_tangan()
	_kemas_kini_lapisan()

func set_mask(mask: int) -> void:
	_mask = mask & 31
	_kemas_kini_lapisan()

func get_mask() -> int:
	return _mask

## Benar bila semua bahagian badan Aurora (Body, Head, Leg, Backpack) dipakai.
func badan_lengkap() -> bool:
	return (_mask & BIT_BADAN_LENGKAP) == BIT_BADAN_LENGKAP

func _sedia_sarung_tangan() -> void:
	var pemain: Node = get_parent()
	if pemain == null:
		return
	var lombong := pemain.get_node_or_null("SpriteLombong") as Sprite2D
	if lombong != null:
		_glove_lombong = _cipta_sarung_tangan("AuroraGloveLombong", LOMBONG_SKALA)
		lombong.add_child(_glove_lombong)
	var alat := pemain.get_node_or_null("SpriteAlat") as Sprite2D
	if alat != null:
		_glove_harvest = _cipta_sarung_tangan("AuroraGloveHarvest", HARVEST_SKALA)
		alat.add_child(_glove_harvest)

func _cipta_sarung_tangan(nama: String, skala: float) -> Sprite2D:
	var g := Sprite2D.new()
	g.name = nama
	g.texture = TEKSTUR_SARUNG_TANGAN
	g.centered = false
	g.scale = Vector2(skala, skala)
	g.visible = false
	g.z_index = 1
	return g

func _kemas_kini_lapisan() -> void:
	for lap in _lapisan:
		var sprite: Sprite2D = lap.get("sprite")
		if is_instance_valid(sprite):
			sprite.visible = (_mask & int(lap.get("bit", 0))) != 0
	_kemas_kini_sarung()

func _process(_delta: float) -> void:
	_kemas_kini_badan()
	_kemas_kini_sarung()

## Selaraskan lapisan badan dengan sprite pemain yang sedang kelihatan.
func _kemas_kini_badan() -> void:
	var pemain: Node = get_parent()
	var ada_lapisan: bool = (_mask & BIT_BADAN_LENGKAP) != 0
	_kemas_kini_visibiliti_sumber(pemain)
	if pemain == null or not ada_lapisan:
		visible = false
		return
	var sumber: Sprite2D = _sumber_state(pemain)
	if sumber == null:
		visible = false
		return
	visible = true
	position = sumber.position
	rotation = sumber.rotation
	var skala: Vector2 = sumber.scale
	if sumber.flip_h:
		skala.x = -skala.x
	if sumber.flip_v:
		skala.y = -skala.y
	scale = skala
	var angkasa_aktif: bool = str(sumber.name).to_lower().contains("angkasa")
	var sx: float = ANGKASA_KONTEN_W / KANVAS_LEBAR
	var sy: float = ANGKASA_KONTEN_H / KANVAS_TINGGI
	var ax: float = ANGKASA_KONTEN_X - KANVAS_KIRI * sx
	var ay: float = ANGKASA_KONTEN_Y - KANVAS_ATAS * sy
	for lap in _lapisan:
		var sprite: Sprite2D = lap.get("sprite")
		if not is_instance_valid(sprite):
			continue
		if angkasa_aktif:
			sprite.rotation = 0.0
			sprite.scale = Vector2(sx, sy)
			sprite.position = Vector2(
				ax - ANGKASA_W * 0.5 + sumber.offset.x,
				ay - ANGKASA_H * 0.5 + sumber.offset.y)
		else:
			sprite.rotation = PI
			sprite.scale = Vector2(sx, sy)
			sprite.position = Vector2(
				BASE_W - ax - BASE_W * 0.5 + sumber.offset.x,
				ANGKASA_H - ay - BASE_ANJAK_Y - BASE_H * 0.5 + sumber.offset.y)

## Sprite sumber ikut state aktif (bukan ikut visible): sprite asal boleh
## tersembunyi oleh animation lombong/harvest atau oleh Aurora sendiri, tetapi
## transform dan arah hadapnya masih perlu disalin ke lapisan Aurora.
func _sumber_state(pemain: Node) -> Sprite2D:
	var angkasa := pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	var base := pemain.get_node_or_null("SpriteBase") as Sprite2D
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa != null:
			if str(semasa.name).to_lower().contains("angkasa"):
				if angkasa != null:
					return angkasa
			elif base != null:
				return base
	if angkasa != null and angkasa.visible and angkasa.texture != null:
		return angkasa
	if base != null and base.visible and base.texture != null:
		return base
	return angkasa if angkasa != null else base

## Bila set badan Aurora lengkap dipakai, sertakan sprite asal supaya tiada
## dua watak bertindih. Bila set ditanggalkan (atau tidak lengkap), pulihkan
## sprite asal state aktif kecuali animation alat sedang menyembunyikannya.
func _kemas_kini_visibiliti_sumber(pemain: Node) -> void:
	if pemain == null:
		return
	var lengkap: bool = (_mask & BIT_BADAN_LENGKAP) == BIT_BADAN_LENGKAP
	if lengkap:
		for nama in ["SpriteAngkasa", "SpriteBase"]:
			var spr := pemain.get_node_or_null(str(nama)) as CanvasItem
			if spr != null and spr.visible:
				spr.visible = false
				if not _sumber_disembunyi.has(str(nama)):
					_sumber_disembunyi.append(str(nama))
		return
	if _sumber_disembunyi.is_empty():
		return
	if _aksi_alat_aktif(pemain):
		# Animation alat akan memulihkan sprite sumber sendiri bila selesai.
		_sumber_disembunyi.clear()
		return
	var sumber := _sumber_state(pemain)
	if sumber != null and _sumber_disembunyi.has(str(sumber.name)):
		sumber.visible = true
	_sumber_disembunyi.clear()

func _aksi_alat_aktif(pemain: Node) -> bool:
	for nama in ["SpriteLombong", "SpriteAlat"]:
		var alat := pemain.get_node_or_null(str(nama)) as CanvasItem
		if alat != null and alat.visible:
			return true
	return false

func _kemas_kini_sarung() -> void:
	var pakai: bool = (_mask & int(BIT_SLOT.get("hand", 0))) != 0
	if is_instance_valid(_glove_lombong):
		_glove_lombong.visible = pakai
		if pakai:
			var lombong := _glove_lombong.get_parent() as Sprite2D
			var bingkai: int = 0
			if lombong != null:
				bingkai = clampi(lombong.frame, 0, LOMBONG_TANGAN.size() - 1)
			var tangan: Vector2 = LOMBONG_TANGAN[bingkai]
			_glove_lombong.position = Vector2(
				tangan.x - LOMBONG_SEL_W * 0.5 - SARUNG_TENGAH.x * LOMBONG_SKALA,
				tangan.y - LOMBONG_SEL_H * 0.5 - SARUNG_TENGAH.y * LOMBONG_SKALA)
	if is_instance_valid(_glove_harvest):
		_glove_harvest.visible = pakai
		if pakai:
			_glove_harvest.position = Vector2(
				HARVEST_TANGAN.x - HARVEST_SEL_W * 0.5 - SARUNG_TENGAH.x * HARVEST_SKALA,
				HARVEST_TANGAN.y - HARVEST_SEL_H * 0.5 - SARUNG_TENGAH.y * HARVEST_SKALA)
