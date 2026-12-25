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
const GunAutoFireRef := preload("res://scene/astro/GunAutoFire.gd")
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
var _sasaran: Node2D = null
var _masa_cooldown: float = 0.0
var _kitar_peluru: int = 0
var _dalam_reload: bool = false
var _masa_reload: float = 0.0


## Mula animasi reload untuk pemain (tempatan atau jauh dalam MP).
static func mula_reload_visual(pemain: Node2D, durasi: float = GunAutoFireRef.MASA_RELOAD) -> Node2D:
	return GunAutoFireRef.mula_reload_visual(pemain, durasi)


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
		_sasaran = null
		_masa_cooldown = 0.0
		_kitar_peluru = 0
		_dalam_reload = false
		_masa_reload = 0.0
		_kemas_kini()
	else:
		_hentikan_auto(get_parent())


func _hentikan_auto(pemain: Node) -> void:
	_sasaran = null
	_masa_cooldown = 0.0
	_kitar_peluru = 0
	_dalam_reload = false
	_masa_reload = 0.0
	if pemain == null or not is_instance_valid(pemain):
		return
	if pemain.has_meta("senjata_sasaran"):
		pemain.remove_meta("senjata_sasaran")
	if pemain.has_meta("senjata_arah"):
		pemain.remove_meta("senjata_arah")
	var ikon = pemain.get_node_or_null("ReloadIcon")
	if ikon != null and ikon.has_method("henti"):
		ikon.call("henti")


func _process(delta: float) -> void:
	if not _aktif:
		return
	var pemain := get_parent()
	if pemain == null or senjata_aktif(pemain) != ID_PISTOL:
		_aktifkan(false)
		return
	_proses_auto_tembak(delta)
	_kemas_kini()


func _proses_auto_tembak(delta: float) -> void:
	var pemain := get_parent()
	if pemain == null or not (pemain is Node2D) or not is_instance_valid(pemain):
		return
	var pemain2d := pemain as Node2D
	# Pemain jauh (MP) tidak menembak tempatan; peluru mereka datang dari server.
	if pemain2d.has_meta("local") and not bool(pemain2d.get_meta("local")):
		return
	var calon: Node2D = GunAutoFireRef.cari_sasaran(pemain2d)
	if calon != null and is_instance_valid(calon):
		_sasaran = calon
		pemain2d.set_meta("senjata_sasaran", calon)
		pemain2d.set_meta("senjata_arah", calon.global_position - pemain2d.global_position)
	else:
		_sasaran = null
		if pemain2d.has_meta("senjata_sasaran"):
			pemain2d.remove_meta("senjata_sasaran")
		if pemain2d.has_meta("senjata_arah"):
			pemain2d.remove_meta("senjata_arah")

	if _dalam_reload:
		_masa_reload = maxf(0.0, _masa_reload - delta)
		if _masa_reload <= 0.0:
			_dalam_reload = false
			var ikon = pemain2d.get_node_or_null("ReloadIcon")
			if ikon != null and ikon.has_method("henti"):
				ikon.call("henti")
		return
	if _masa_cooldown > 0.0:
		_masa_cooldown = maxf(0.0, _masa_cooldown - delta)
	if _sasaran == null or _masa_cooldown > 0.0:
		return
	_tembak_auto(pemain2d, _sasaran)


func _tembak_auto(pemain: Node2D, sasaran: Node2D) -> void:
	if sasaran == null or not is_instance_valid(sasaran):
		return
	var asal: Vector2 = GunAutoFireRef.posisi_tembak(pemain)
	if NetworkManager.aktif:
		var id_musuh: int = int(sasaran.get_meta("id_server", sasaran.get_meta("id_net", 0)))
		if id_musuh <= 0:
			return
		NetworkManager.send({
			"type": "gun_shot",
			"id_musuh": id_musuh,
			"dx": asal.x,
			"dy": asal.y,
		})
	else:
		GunAutoFireRef.tembak_sp(pemain, sasaran)
	_kitar_peluru += 1
	_masa_cooldown = GunAutoFireRef.COOLDOWN
	Sfx.mainkan_di("tembakan", asal, -7.0)
	if _kitar_peluru >= GunAutoFireRef.PELURU_SEBELUM_RELOAD:
		_kitar_peluru = 0
		_dalam_reload = true
		_masa_reload = GunAutoFireRef.MASA_RELOAD
		GunAutoFireRef.mula_reload_visual(pemain, GunAutoFireRef.MASA_RELOAD)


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
	# Auto-aim: muncung pistol menghala tepat ke sasaran yang dipilih.
	if pemain.has_meta("senjata_sasaran"):
		var sasaran = pemain.get_meta("senjata_sasaran")
		if sasaran != null and is_instance_valid(sasaran) and sasaran is Node2D:
			var ke_sasaran: Vector2 = pemain.to_local((sasaran as Node2D).global_position) - position
			if ke_sasaran.length() > 0.001:
				rotation = ke_sasaran.angle()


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
