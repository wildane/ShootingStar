extends Sprite2D

## Visual pistol dalam tangan pemain tempatan (SP & MP).
## Node "Pistol" ialah anak kepada pemain; ia mengikut arah hadap sprite
## pemain (BaseState/SpriteBase atau AngkasaState/SpriteAngkasa) dan guna
## skala sprite pemain sedia ada. Hanya pistol (item_0043) yang dipaparkan.

const ID_PISTOL: String = "item_0043"
const META_SENJATA: String = "senjata_aktif"
const TEKSTUR_PISTOL: Texture2D = preload("res://scene/astro/pistol_topdown.png")
const SKALA_LALAI: float = 0.037
## Anjakan pistol ke tangan kanan pemain, dalam piksel sprite (didaftar
## skala sprite). X = ke depan ikut arah hadap, Y = ke sisi kanan pemain.
const OFFSET_DEPAN_PX: float = 40.0
const OFFSET_KANAN_PX: float = 58.0

var _aktif: bool = false


static func senjata_aktif(pemain: Node) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return ""
	return str(pemain.get_meta(META_SENJATA, ""))


## Tetapkan senjata aktif pada pemain. "" atau selain pistol menyembunyikan
## visual pistol. Item lain tidak diubah.
static func set_senjata(pemain: Node, id_item: String) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var id_bersih: String = ID_PISTOL if id_item == ID_PISTOL else ""
	pemain.set_meta(META_SENJATA, id_bersih)
	var nod = pemain.get_node_or_null("Pistol")
	if id_bersih == ID_PISTOL:
		if nod == null:
			nod = new()
			nod.name = "Pistol"
			pemain.add_child(nod)
		if nod != null and nod.has_method("_aktifkan"):
			nod.call("_aktifkan", true)
	elif nod != null and is_instance_valid(nod) and nod.has_method("_aktifkan"):
		nod.call("_aktifkan", false)


func _ready() -> void:
	texture = TEKSTUR_PISTOL
	centered = true
	z_index = 1
	_aktif = false
	visible = false
	set_process(false)
	var pemain := get_parent()
	if pemain != null and senjata_aktif(pemain) == ID_PISTOL:
		_aktifkan(true)


func _aktifkan(aktif: bool) -> void:
	_aktif = aktif
	visible = aktif
	set_process(aktif)
	if aktif:
		_kemas_kini()


func _process(_delta: float) -> void:
	if not _aktif:
		return
	var pemain := get_parent()
	if pemain == null or senjata_aktif(pemain) != ID_PISTOL:
		_aktifkan(false)
		return
	_kemas_kini()


func _kemas_kini() -> void:
	var pemain := get_parent()
	if pemain == null:
		return
	var angkasa := _di_angkasa(pemain)
	var nama_sumber: String = "SpriteAngkasa" if angkasa else "SpriteBase"
	var sumber := pemain.get_node_or_null(nama_sumber) as Node2D
	if sumber == null:
		sumber = pemain as Node2D
	if sumber == null:
		return
	# Arah muncung pistol: imej menghadap kanan pada putaran 0. SpriteBase
	# menghadap bawah pada 0°, SpriteAngkasa menghadap atas pada 0°.
	rotation = sumber.rotation + (-PI * 0.5 if angkasa else PI * 0.5)
	if sumber != pemain:
		var skala: Vector2 = sumber.scale
		scale = Vector2(absf(skala.x), absf(skala.y))
	else:
		scale = Vector2(SKALA_LALAI, SKALA_LALAI)
	position = (Vector2(OFFSET_DEPAN_PX, 0.0) + Vector2(0.0, OFFSET_KANAN_PX)).rotated(rotation) * scale.x


func _di_angkasa(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa is Node:
			return str((semasa as Node).name).to_lower().contains("angkasa")
	return false
