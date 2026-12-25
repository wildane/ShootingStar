extends Sprite2D

## Visual pistol dalam tangan pemain tempatan (SP & MP).
## Node "Pistol" ialah anak kepada pemain; ia mengikut arah hadap sprite
## pemain (BaseState/SpriteBase atau AngkasaState/SpriteAngkasa) dan guna
## skala sprite pemain sedia ada. Hanya pistol (item_0043) yang dipaparkan.

const ID_PISTOL: String = "item_0043"
const META_SENJATA: String = "senjata_aktif"
const META_TANGAN: String = "senjata_tangan"
const TEKSTUR_PISTOL: Texture2D = preload("res://scene/astro/pistol_topdown.png")
const SKALA_LALAI: float = 0.037
const DefinisiRef := preload("res://scene/astro/DefinisiPeralatan.gd")
## Titik pegangan tangan kanan dalam piksel bingkai sumber, relatif pusat
## bingkai (400x330 base / 400x450 angkasa). Nilai dipilih pada tepi luar
## sarung tangan kanan supaya pistol berada di luar siluet badan dan tidak
## bertindih dengan helmet. Base (menghadap bawah): glove kanan di kiri
## bingkai, x = -198 (pinggir luar glove, badan mula ~x=21). Angkasa
## (menghadap atas): glove kanan di kanan bingkai, x = +200 (tepi glove ~377).
const ANCHOR_BASE: Vector2 = Vector2(-198.0, -15.0)  # (2, 150) pada 400x330
const ANCHOR_ANGKASA: Vector2 = Vector2(200.0, -50.0) # (400, 175) pada 400x450
## Cermin sisi untuk Left Hand (tangan kiri di sebelah bertentangan).
const ANCHOR_KIRI_BASE: Vector2 = Vector2(198.0, -15.0)
const ANCHOR_KIRI_ANGKASA: Vector2 = Vector2(-200.0, -50.0)

var _aktif: bool = false


static func senjata_aktif(pemain: Node) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return ""
	return str(pemain.get_meta(META_SENJATA, ""))


## Tangan yang memegang pistol aktif: "left_hand", "right_hand" atau "".
static func tangan_senjata(pemain: Node) -> String:
	if pemain == null or not is_instance_valid(pemain):
		return ""
	var t: String = str(pemain.get_meta(META_TANGAN, ""))
	return t if t == "left_hand" or t == "right_hand" else ""


static func _tangan_pistol_dari_slot(pemain: Node) -> String:
	var mentah = pemain.get_meta("pilihan_tool_weapon", {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return ""
	if str((mentah as Dictionary).get("right_hand", "")) == ID_PISTOL:
		return "right_hand"
	if str((mentah as Dictionary).get("left_hand", "")) == ID_PISTOL:
		return "left_hand"
	return ""


## Tetapkan senjata aktif pada pemain. "" atau selain pistol menyembunyikan
## visual pistol. Item lain tidak diubah. `tangan` menentukan Left/Right Hand.
static func set_senjata(pemain: Node, id_item: String, tangan: String = "") -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var id_bersih: String = ID_PISTOL if id_item == ID_PISTOL else ""
	var t_bersih: String = ""
	if id_bersih == ID_PISTOL:
		if tangan == "left_hand" or tangan == "right_hand":
			t_bersih = tangan
		else:
			t_bersih = _tangan_pistol_dari_slot(pemain)
	pemain.set_meta(META_SENJATA, id_bersih)
	pemain.set_meta(META_TANGAN, t_bersih)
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
	# Di atas lapisan Aurora/cutout (z mutlak 12) dan SpriteAlat (z 1)
	# supaya pistol kekal kelihatan walaupun memakai suit Aurora.
	z_index = 3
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
	var arah_asas: float = -PI * 0.5 if angkasa else PI * 0.5
	var spr := sumber as Sprite2D
	if spr != null and spr != pemain and spr.texture != null:
		var skala: Vector2 = spr.scale
		scale = Vector2(absf(skala.x), absf(skala.y))
		var kepala: Dictionary = _gerak_kepala(spr, angkasa)
		rotation = spr.rotation + arah_asas + float(kepala.get("sudut", 0.0))
		var kiri: bool = tangan_senjata(pemain) == "left_hand"
		var anchor: Vector2
		if angkasa:
			anchor = ANCHOR_KIRI_ANGKASA if kiri else ANCHOR_ANGKASA
		else:
			anchor = ANCHOR_KIRI_BASE if kiri else ANCHOR_BASE
		var pangkah: Vector2 = anchor
		var pangsi: Vector2 = kepala.get("pangsi", Vector2.ZERO)
		var sudut: float = float(kepala.get("sudut", 0.0))
		if not kepala.is_empty():
			pangkah = pangsi + (anchor - pangsi).rotated(sudut)
		pangkah += kepala.get("ofset", Vector2.ZERO)
		pangkah += spr.offset
		position = pangkah.rotated(spr.rotation) * scale.x
	else:
		if spr != null and spr != pemain:
			var skala_s: Vector2 = spr.scale
			scale = Vector2(absf(skala_s.x), absf(skala_s.y))
		else:
			scale = Vector2(SKALA_LALAI, SKALA_LALAI)
		rotation = sumber.rotation + arah_asas
		var kiri_lalai: bool = tangan_senjata(pemain) == "left_hand"
		var anchor_lalai: Vector2
		if angkasa:
			anchor_lalai = ANCHOR_KIRI_ANGKASA if kiri_lalai else ANCHOR_ANGKASA
		else:
			anchor_lalai = ANCHOR_KIRI_BASE if kiri_lalai else ANCHOR_BASE
		var ofset_lalai: Vector2 = spr.offset if spr != null else Vector2.ZERO
		position = (anchor_lalai + ofset_lalai).rotated(sumber.rotation) * scale.x


## Gerak kepala untuk bingkai animasi semasa (idle/jalan/terapung).
## Nilai offset dan sudut diambil daripada jadual animasi asal yang sama
## dipakai AuroraVisual, jadi pistol ikut gerakan helmet pada setiap bingkai.
func _gerak_kepala(sumber: Sprite2D, angkasa: bool) -> Dictionary:
	var keluarga: String = "terapung_idle" if angkasa else "idle"
	if sumber.texture != null:
		match sumber.texture.resource_path.get_file():
			"astro_idle_base.png":
				keluarga = "idle"
			"astro_walk_base.png":
				keluarga = "jalan"
			"astro_float_idle.png":
				keluarga = "terapung_idle"
			"astro_float_move.png":
				keluarga = "terapung_move"
	var anim: Dictionary = DefinisiRef.ANIMASI_BAHAGIAN.get(keluarga, {}).get("kepala", {})
	if anim.is_empty():
		return {}
	var bingkai: int = clampi(int(sumber.frame), 0, 3)
	var sudut_deg: float = 0.0
	var sudut_data = anim.get("sudut", [])
	if typeof(sudut_data) == TYPE_ARRAY and not (sudut_data as Array).is_empty():
		sudut_deg = float((sudut_data as Array)[clampi(bingkai, 0, (sudut_data as Array).size() - 1)])
	var ofset: Vector2 = Vector2.ZERO
	var ofset_data = anim.get("offset", [])
	if typeof(ofset_data) == TYPE_ARRAY and not (ofset_data as Array).is_empty():
		var v = (ofset_data as Array)[clampi(bingkai, 0, (ofset_data as Array).size() - 1)]
		if typeof(v) == TYPE_VECTOR2:
			ofset = v
	var geo: Dictionary = DefinisiRef.geometri_bahagian(keluarga, "kepala")
	var pangsi: Vector2 = Vector2.ZERO
	if not geo.is_empty():
		pangsi = Vector2(
			float(geo.get("x0", 0.0)) + float(geo.get("w", 0.0)) * 0.5 - float(geo.get("fw", 0.0)) * 0.5,
			float(geo.get("y0", 0.0)) + float(geo.get("h", 0.0)) * 0.5 - float(geo.get("fh", 0.0)) * 0.5)
	return {
		"sudut": deg_to_rad(sudut_deg),
		"ofset": ofset,
		"pangsi": pangsi,
	}


func _di_angkasa(pemain: Node) -> bool:
	var sm := pemain.get_node_or_null("StateMachine")
	if sm != null:
		var semasa = sm.get("state_sekarang")
		if semasa is Node:
			return str((semasa as Node).name).to_lower().contains("angkasa")
	return false
