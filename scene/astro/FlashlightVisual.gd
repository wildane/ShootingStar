extends Node2D

## Visual Flashlight dalam tangan pemain (SP & MP).
## Node "FlashlightVisual" anak kepada pemain; sprite pegang mendatar dengan
## hujung ke kanan, mengikut arah sprite pemain dan bergoyang sedikit semasa
## dipegang. Hanya kelihatan bila Flashlight berada di Left Hand / Right Hand.

const TEKSTUR: Texture2D = preload("res://scene/Item/0047Flashlight/flashlight_pegang_256-1.png")
const SKALA_VISUAL: float = 1.45
const OFFSET_GOYANG: float = 0.35
const SUDUT_GOYANG: float = 0.035
const ANCHOR_BASE_KANAN: Vector2 = Vector2(-198.0, -15.0)
const ANCHOR_BASE_KIRI: Vector2 = Vector2(198.0, -15.0)
const ANCHOR_ANGKASA_KANAN: Vector2 = Vector2(200.0, -50.0)
const ANCHOR_ANGKASA_KIRI: Vector2 = Vector2(-200.0, -50.0)
const SKALA_LALAI: float = 0.037
## Hujung kanan muncung dalam piksel tekstur (pusat = 128; kandungan alpha 21..223).
const MUNCUNG_X: float = 95.0

var _kanan: Sprite2D = null
var _kiri: Sprite2D = null
var _aktif_kanan: bool = false
var _aktif_kiri: bool = false
var _masa: float = 0.0

## Posisi muncung lampu dalam koordinat dunia untuk tangan yang memegang.
## Dipanggil oleh kawalan kawasan sebagai asalan kon dan raycast.
static func muncung_dunia(pemain: Node, tangan: String) -> Vector2:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return Vector2.ZERO
	var nod := pemain.get_node_or_null("FlashlightVisual")
	if nod != null and nod.has_method("posisi_muncung"):
		nod.call("_kemas_kini")
		var p = nod.call("posisi_muncung", tangan)
		if p is Vector2:
			return p
	return (pemain as Node2D).global_position

## Tetapkan Flashlight yang dipegang pada tangan kanan/kiri. Node visual
## dicipta sekali sahaja dan disembunyikan bila tiada Flashlight di tangan.
static func set_flashlight(pemain: Node, kanan: bool, kiri: bool) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var nod := pemain.get_node_or_null("FlashlightVisual") as Node2D
	if nod == null:
		if not kanan and not kiri:
			return
		nod = new()
		nod.name = "FlashlightVisual"
		pemain.add_child(nod)
	nod.call("_tetapkan", kanan, kiri)


func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	process_priority = 101
	_sediakan()
	_kemas_kini()


func _sediakan() -> void:
	if _kanan == null or not is_instance_valid(_kanan):
		_kanan = Sprite2D.new()
		_kanan.name = "FlashlightKanan"
		_kanan.texture = TEKSTUR
		_kanan.centered = true
		_kanan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_kanan)
	if _kiri == null or not is_instance_valid(_kiri):
		_kiri = Sprite2D.new()
		_kiri.name = "FlashlightKiri"
		_kiri.texture = TEKSTUR
		_kiri.centered = true
		_kiri.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_kiri)


func posisi_muncung(tangan: String) -> Vector2:
	if tangan != "right_hand" and tangan != "left_hand":
		return global_position
	_sediakan()
	var spr: Sprite2D = _kanan if tangan == "right_hand" else _kiri
	if spr == null or not is_instance_valid(spr) or not spr.visible:
		return global_position
	var hala: Vector2 = Vector2.RIGHT.rotated(spr.global_rotation)
	var skala_x: float = absf(spr.global_transform.get_scale().x)
	return spr.global_position + hala * (MUNCUNG_X * skala_x)


func _tetapkan(kanan: bool, kiri: bool) -> void:
	_aktif_kanan = kanan
	_aktif_kiri = kiri
	_sediakan()
	visible = kanan or kiri
	set_process(visible)
	if visible:
		_masa = 0.0
	_kemas_kini()


func _process(delta: float) -> void:
	if not _aktif_kanan and not _aktif_kiri:
		return
	_masa += delta
	_kemas_kini()


func _di_angkasa(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm == null:
		return false
	var semasa = sm.get("state_sekarang")
	if semasa == null:
		return false
	return str(semasa.name).to_lower().contains("angkasa")


func _kemas_kini() -> void:
	var pemain := get_parent()
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return
	var angkasa := _di_angkasa(pemain)
	var sumber := pemain.get_node_or_null("SpriteAngkasa" if angkasa else "SpriteBase") as Node2D
	if sumber == null:
		sumber = pemain as Node2D
	if sumber == null:
		return
	var arah_asas: float = -PI * 0.5 if angkasa else PI * 0.5
	var spr := sumber as Sprite2D
	var skala: Vector2 = Vector2(SKALA_LALAI, SKALA_LALAI)
	var ofset: Vector2 = Vector2.ZERO
	var rotasi: float = sumber.rotation
	if spr != null and spr != pemain and spr.texture != null:
		skala = Vector2(absf(spr.scale.x), absf(spr.scale.y))
		ofset = spr.offset
		rotasi = spr.rotation
	var skala_spr: Vector2 = skala * SKALA_VISUAL
	_kemas_satu(_kanan, _aktif_kanan, angkasa, rotasi, ofset, skala, skala_spr, arah_asas, 0.0)
	_kemas_satu(_kiri, _aktif_kiri, angkasa, rotasi, ofset, skala, skala_spr, arah_asas, PI * 0.5)


func _kemas_satu(spr: Sprite2D, aktif: bool, angkasa: bool, rotasi: float,
		ofset: Vector2, skala: Vector2, skala_spr: Vector2, arah_asas: float,
		fasa: float) -> void:
	if spr == null or not is_instance_valid(spr):
		return
	spr.visible = aktif
	if not aktif:
		return
	var anchor: Vector2
	if angkasa:
		anchor = ANCHOR_ANGKASA_KIRI if spr == _kiri else ANCHOR_ANGKASA_KANAN
	else:
		anchor = ANCHOR_BASE_KIRI if spr == _kiri else ANCHOR_BASE_KANAN
	var kedudukan: Vector2 = (anchor + ofset).rotated(rotasi) * skala.x
	kedudukan += Vector2(0.0, sin(_masa * 4.0 + fasa) * OFFSET_GOYANG)
	spr.position = kedudukan
	spr.rotation = rotasi + arah_asas + sin(_masa * 4.5 + fasa) * SUDUT_GOYANG
	spr.scale = skala_spr
	spr.texture = TEKSTUR
