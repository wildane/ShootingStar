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
const SuluhanRef := preload("res://scene/Area/TheAquaHusk/SuluhanAquaHusk.gd")
const DurabilityRef := preload("res://scene/Item/Durability.gd")
const GunUpgradeRef := preload("res://scene/astro/GunUpgrade.gd")
const TEKSTUR_LAMPU_OFF: Texture2D = preload("res://scene/astro/gun_lamp_unlit.png")
const TEKSTUR_LAMPU_ON: Texture2D = preload("res://scene/astro/gun_lamp_lit.png")
const META_LAMPU_GUN: String = "lampu_gun_tangan"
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
var _tangan_tetap: String = ""
var _kawal_tembak: bool = true
var _disembunyi_reload: bool = false
var _senarai_reload: Array = []
var _indeks_reload: int = 0
var _durasi_reload: float = 0.0
var _lampu: Sprite2D = null


## Mula animasi reload untuk pemain (tempatan atau jauh dalam MP).
static func mula_reload_visual(pemain: Node2D, durasi: float = GunAutoFireRef.MASA_RELOAD,
		tangan: String = "right_hand") -> Node2D:
	return GunAutoFireRef.mula_reload_visual(pemain, durasi, tangan)


## Mula urutan reload penuh (pistol tersembunyi + ikon) untuk pemain jauh MP.
static func mula_reload_remote(pemain: Node2D, senarai_tangan: Array,
		durasi: float = GunAutoFireRef.MASA_RELOAD) -> Node2D:
	if pemain == null or not is_instance_valid(pemain):
		return null
	if senarai_tangan.is_empty():
		senarai_tangan = ["right_hand"]
	var nod := pemain.get_node_or_null("Pistol") as Node2D
	if nod == null or not is_instance_valid(nod) or not nod.has_method("mula_reload_urut"):
		return GunAutoFireRef.mula_reload_visual(pemain, durasi, str(senarai_tangan[0]))
	nod.call("mula_reload_urut", senarai_tangan, durasi)
	return nod


## Senarai tangan yang memegang Gun, kanan dahulu (kanan -> kiri untuk dua pistol).
static func tangan_pistol_tersedia(pemain: Node) -> Array:
	var hasil: Array = []
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	var mentah = pemain.get_meta("pilihan_tool_weapon", {})
	if typeof(mentah) != TYPE_DICTIONARY:
		return hasil
	var d: Dictionary = mentah
	if str(d.get("right_hand", "")) == ID_PISTOL:
		hasil.append("right_hand")
	if str(d.get("left_hand", "")) == ID_PISTOL:
		hasil.append("left_hand")
	return hasil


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
	var senarai: Array = tangan_pistol_tersedia(pemain)
	return str(senarai[0]) if not senarai.is_empty() else ""


static func _pastikan_nod(pemain: Node, nama: String) -> Node2D:
	var nod := pemain.get_node_or_null(nama) as Node2D
	if nod != null and is_instance_valid(nod):
		return nod
	nod = new()
	nod.name = nama
	pemain.add_child(nod)
	return nod


## Tetapkan senjata aktif pada pemain. "" atau selain pistol menyembunyikan
## visual pistol. Item lain tidak diubah. Dua Gun (kanan + kiri) -> dua visual.
static func set_senjata(pemain: Node, id_item: String, tangan: String = "") -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	var pistol_ada: bool = id_item == ID_PISTOL
	var tangan_list: Array = tangan_pistol_tersedia(pemain) if pistol_ada else []
	if pistol_ada and tangan_list.is_empty() and (tangan == "left_hand" or tangan == "right_hand"):
		tangan_list.append(tangan)
	var id_bersih: String = ID_PISTOL if pistol_ada and not tangan_list.is_empty() else ""
	var t_bersih: String = str(tangan_list[0]) if not tangan_list.is_empty() else ""
	pemain.set_meta(META_SENJATA, id_bersih)
	pemain.set_meta(META_TANGAN, t_bersih)
	var nod := _pastikan_nod(pemain, "Pistol")
	if id_bersih == ID_PISTOL:
		nod.call("_sediakan", t_bersih, true)
		nod.call("_aktifkan", true)
	elif nod != null:
		nod.call("_aktifkan", false)
	var kiri := _pastikan_nod(pemain, "PistolKiri")
	if id_bersih == ID_PISTOL and tangan_list.size() >= 2:
		kiri.call("_sediakan", "left_hand", false)
		kiri.call("_aktifkan", true)
	elif kiri != null:
		kiri.call("_matikan_visual")


## Posisi muncung lampu Gun dalam koordinat dunia (untuk cahaya kawasan gelap).
static func muncung_dunia(pemain: Node, tangan: String) -> Vector2:
	if pemain == null or not is_instance_valid(pemain) or not (pemain is Node2D):
		return Vector2.ZERO
	for nama in ["Pistol", "PistolKiri"]:
		var nod = pemain.get_node_or_null(nama)
		if nod == null or not is_instance_valid(nod) or not (nod is Node2D):
			continue
		if str(nod.get("_tangan_tetap")) != tangan:
			continue
		if nod.has_method("_kemas_kini"):
			nod.call("_kemas_kini")
		if nod.has_method("posisi_muncung"):
			var p = nod.call("posisi_muncung")
			if p is Vector2:
				return p
	return (pemain as Node2D).global_position

## Nyalakan/padamkan visual lampu pada pistol dalam tangan (dipanggil kawasan gelap).
static func set_lampu_menyala(pemain: Node, tangan: String, menyala: bool) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	pemain.set_meta(META_LAMPU_GUN, tangan if menyala and (tangan == "left_hand" or tangan == "right_hand") else "")
	for nama in ["Pistol", "PistolKiri"]:
		var nod = pemain.get_node_or_null(nama)
		if nod != null and is_instance_valid(nod) and nod.has_method("_kemas_kini"):
			nod.call("_kemas_kini")

func _ready() -> void:
	texture = TEKSTUR_PISTOL
	centered = true
	_sediakan_lampu()
	# Di atas lapisan Aurora/cutout (z mutlak 12) dan SpriteAlat (z 1)
	# supaya pistol kekal kelihatan walaupun memakai suit Aurora.
	z_index = 3
	_aktif = false
	visible = false
	set_process(false)
	var pemain := get_parent()
	if _tangan_tetap != "left_hand" and _tangan_tetap != "right_hand":
		_tangan_tetap = tangan_senjata(pemain) if pemain != null else "right_hand"
		if _tangan_tetap == "":
			_tangan_tetap = "right_hand"
	if pemain != null and senjata_aktif(pemain) == ID_PISTOL:
		_aktifkan(true)


func _sediakan(tangan_baru: String, kawal_tembak: bool) -> void:
	_tangan_tetap = tangan_baru if tangan_baru == "left_hand" or tangan_baru == "right_hand" else ""
	_kawal_tembak = kawal_tembak


func _sediakan_lampu() -> void:
	if _lampu != null and is_instance_valid(_lampu):
		return
	_lampu = Sprite2D.new()
	_lampu.name = "LampuGun"
	_lampu.texture = TEKSTUR_LAMPU_OFF
	_lampu.centered = true
	_lampu.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_lampu.position = Vector2(82.0, 26.0)
	_lampu.scale = Vector2(0.62, 0.62)
	_lampu.visible = false
	add_child(_lampu)

func _kemas_lampu(pemain: Node) -> void:
	_sediakan_lampu()
	if _lampu == null or not is_instance_valid(_lampu):
		return
	var data: Dictionary = DurabilityRef.data_alat(pemain, _tangan_tetap) if pemain != null else {}
	var ada_lampu: bool = GunUpgradeRef.lamp_terpasang(data)
	if not ada_lampu:
		_lampu.visible = false
		return
	var menyala: bool = str(pemain.get_meta(META_LAMPU_GUN, "")) == _tangan_tetap
	_lampu.texture = TEKSTUR_LAMPU_ON if menyala else TEKSTUR_LAMPU_OFF
	_lampu.visible = not _disembunyi_reload

## Posisi lens lampu dalam koordinat dunia untuk pistol ini.
func posisi_muncung() -> Vector2:
	if _lampu != null and is_instance_valid(_lampu) and _lampu.visible:
		return _lampu.to_global(Vector2(28.0, 0.0))
	return to_global(Vector2(96.0, 8.0))

func _matikan_visual() -> void:
	if _lampu != null and is_instance_valid(_lampu):
		_lampu.visible = false
	_aktif = false
	_disembunyi_reload = false
	visible = false
	set_process(false)
	_tangan_tetap = ""
	_kawal_tembak = false
	_dalam_reload = false
	_masa_reload = 0.0
	_senarai_reload = []
	_indeks_reload = 0
	_sasaran = null
	_masa_cooldown = 0.0
	_kitar_peluru = 0


func _set_status_reload(ya: bool) -> void:
	if _kawal_tembak:
		return
	_dalam_reload = ya
	if not ya:
		_masa_reload = 0.0


func _pistol_semua_aktif(pemain: Node) -> Array:
	var hasil: Array = []
	if pemain == null or not is_instance_valid(pemain):
		return hasil
	for tangan in tangan_pistol_tersedia(pemain):
		var nod: Node2D = GunAutoFireRef.node_pistol_tangan(pemain, str(tangan))
		if nod != null and is_instance_valid(nod) and not hasil.has(nod):
			hasil.append(nod)
	if hasil.is_empty() and _aktif:
		hasil.append(self)
	return hasil


func _set_disembunyi_reload(ya: bool) -> void:
	_disembunyi_reload = ya
	visible = _aktif and not ya


func _bersih_reload_semua(pemain: Node) -> void:
	if pemain == null or not is_instance_valid(pemain):
		return
	GunAutoFireRef.hentikan_semua_ikon_reload(pemain as Node2D)
	for nama in ["Pistol", "PistolKiri"]:
		var nod = pemain.get_node_or_null(nama)
		if nod != null and nod.has_method("_set_disembunyi_reload"):
			nod.call("_set_disembunyi_reload", false)


func _aktifkan(aktif: bool) -> void:
	_aktif = aktif
	_disembunyi_reload = false
	visible = aktif
	set_process(aktif)
	if aktif:
		_sasaran = null
		_masa_cooldown = 0.0
		_kitar_peluru = 0
		_dalam_reload = false
		_masa_reload = 0.0
		_senarai_reload = []
		_indeks_reload = 0
		if _kawal_tembak:
			_bersih_reload_semua(get_parent())
			visible = true
		_kemas_kini()
	else:
		_hentikan_auto(get_parent())


func _hentikan_auto(pemain: Node) -> void:
	_sasaran = null
	_masa_cooldown = 0.0
	_kitar_peluru = 0
	_dalam_reload = false
	_masa_reload = 0.0
	_senarai_reload = []
	_indeks_reload = 0
	_disembunyi_reload = false
	if pemain == null or not is_instance_valid(pemain):
		return
	if _kawal_tembak:
		if pemain.has_meta("senjata_sasaran"):
			pemain.remove_meta("senjata_sasaran")
		if pemain.has_meta("senjata_arah"):
			pemain.remove_meta("senjata_arah")
		_bersih_reload_semua(pemain)


func _process(delta: float) -> void:
	if not _aktif:
		return
	var pemain := get_parent()
	if pemain == null or senjata_aktif(pemain) != ID_PISTOL:
		_aktifkan(false)
		return
	_proses_auto_tembak(delta)
	_kemas_kini()


func _dalam_kapal(pemain: Node2D) -> bool:
	if pemain == null or not is_instance_valid(pemain):
		return false
	return pemain.is_in_group("DalamKapal") or bool(pemain.get_meta("dalam_kapal", false))


func _proses_auto_tembak(delta: float) -> void:
	if not _kawal_tembak:
		return
	var pemain := get_parent()
	if pemain == null or not (pemain is Node2D) or not is_instance_valid(pemain):
		return
	var hc_mati = pemain.get_node_or_null("HealthComponent")
	if hc_mati != null and bool(hc_mati.get("is_dead")):
		return
	var pemain2d := pemain as Node2D
	var pistol_list: Array = _pistol_semua_aktif(pemain2d)
	if pistol_list.is_empty():
		return
	var tempatan: bool = not pemain2d.has_meta("local") or bool(pemain2d.get_meta("local"))
	if _dalam_kapal(pemain2d):
		# Dalam kapal: pistol tidak membidik dan tidak menembak.
		for nod in pistol_list:
			if nod != null and is_instance_valid(nod):
				nod.set("_sasaran", null)
		if pemain2d.has_meta("senjata_sasaran"):
			pemain2d.remove_meta("senjata_sasaran")
		if pemain2d.has_meta("senjata_arah"):
			pemain2d.remove_meta("senjata_arah")
		if _dalam_reload:
			_proses_reload(pemain2d, delta)
		return
	if tempatan:
		var sasaran_utama: Node2D = null
		for i in range(pistol_list.size()):
			var nod := pistol_list[i] as Node2D
			if nod == null or not is_instance_valid(nod):
				continue
			var calon: Node2D = null
			var tangan_nod: String = str(nod.get("_tangan_tetap"))
			var asal_nod: Vector2 = nod.global_position
			if nod.has_method("posisi_muncung"):
				var pm = nod.call("posisi_muncung")
				if pm is Vector2:
					asal_nod = pm as Vector2
			if i > 0 and sasaran_utama != null and is_instance_valid(sasaran_utama):
				# Tangan kedua utamakan sasaran lain supaya dua pistol boleh
				# menembak dua musuh berbeza; jika tiada, boleh sasaran sama.
				calon = GunAutoFireRef.cari_sasaran(pemain2d,
					GunAutoFireRef.JARAK_SASARAN, GunAutoFireRef.SUDUT_HADAPAN_DEG,
					asal_nod, [sasaran_utama], tangan_nod)
				if calon == null:
					calon = GunAutoFireRef.cari_sasaran(pemain2d,
						GunAutoFireRef.JARAK_SASARAN, GunAutoFireRef.SUDUT_HADAPAN_DEG,
						asal_nod, [], tangan_nod)
			else:
				calon = GunAutoFireRef.cari_sasaran(pemain2d,
					GunAutoFireRef.JARAK_SASARAN, GunAutoFireRef.SUDUT_HADAPAN_DEG,
					asal_nod, [], tangan_nod)
			nod.set("_sasaran", calon)
			if i == 0:
				sasaran_utama = calon
		var sasaran_meta: Node2D = sasaran_utama
		if sasaran_meta == null:
			for nod in pistol_list:
				if nod == null or not is_instance_valid(nod):
					continue
				var s = nod.get("_sasaran")
				if s != null and is_instance_valid(s) and s is Node2D:
					sasaran_meta = s as Node2D
					break
		if sasaran_meta != null and is_instance_valid(sasaran_meta):
			pemain2d.set_meta("senjata_sasaran", sasaran_meta)
			pemain2d.set_meta("senjata_arah", sasaran_meta.global_position - pemain2d.global_position)
		else:
			if pemain2d.has_meta("senjata_sasaran"):
				pemain2d.remove_meta("senjata_sasaran")
			if pemain2d.has_meta("senjata_arah"):
				pemain2d.remove_meta("senjata_arah")

	if _dalam_reload:
		_proses_reload(pemain2d, delta)
		return
	if not tempatan:
		return
	for nod in pistol_list:
		if nod == null or not is_instance_valid(nod):
			continue
		var cd := float(nod.get("_masa_cooldown"))
		if cd > 0.0:
			nod.set("_masa_cooldown", maxf(0.0, cd - delta))
	var perlu_reload := false
	for nod in pistol_list:
		if nod == null or not is_instance_valid(nod):
			continue
		var sasaran = nod.get("_sasaran")
		if sasaran == null or not is_instance_valid(sasaran) or not (sasaran is Node2D):
			continue
		if float(nod.get("_masa_cooldown")) > 0.0:
			continue
		if not _tembak_pistol(pemain2d, nod, sasaran as Node2D):
			continue
		var kitar := int(nod.get("_kitar_peluru")) + 1
		nod.set("_kitar_peluru", kitar)
		nod.set("_masa_cooldown", GunAutoFireRef.COOLDOWN)
		if kitar >= GunAutoFireRef.PELURU_SEBELUM_RELOAD:
			perlu_reload = true
	if perlu_reload:
		for nod in pistol_list:
			if nod != null and is_instance_valid(nod):
				nod.set("_kitar_peluru", 0)
		var senarai: Array = tangan_pistol_tersedia(pemain2d)
		if senarai.is_empty():
			senarai = [_tangan_tetap if _tangan_tetap != "" else "right_hand"]
		mula_reload_urut(senarai, GunAutoFireRef.MASA_RELOAD)


## Mula urutan reload: satu tangan 3 s, dua pistol kanan dahulu kemudian kiri (6 s).
func mula_reload_urut(senarai_tangan: Array, durasi: float = 0.0) -> void:
	var pemain := get_parent()
	if pemain == null or not (pemain is Node2D) or not is_instance_valid(pemain):
		return
	var bersih: Array = []
	for t in senarai_tangan:
		var ts := str(t)
		if (ts == "left_hand" or ts == "right_hand") and not bersih.has(ts):
			bersih.append(ts)
	if bersih.is_empty():
		return
	_durasi_reload = maxf(durasi, 0.001) if durasi > 0.0 else GunAutoFireRef.MASA_RELOAD
	_senarai_reload = bersih
	_indeks_reload = 0
	_dalam_reload = true
	_masa_reload = _durasi_reload
	for nod in _pistol_semua_aktif(pemain):
		if nod != null and is_instance_valid(nod):
			nod.set("_kitar_peluru", 0)
			if nod != self and nod.has_method("_set_status_reload"):
				nod.call("_set_status_reload", true)
	_mula_giliran_reload(pemain as Node2D, str(_senarai_reload[0]))


func _mula_giliran_reload(pemain: Node2D, tangan: String) -> void:
	var nod: Node2D = GunAutoFireRef.node_pistol_tangan(pemain, tangan)
	if nod != null and nod.has_method("_set_disembunyi_reload"):
		nod.call("_set_disembunyi_reload", true)
	GunAutoFireRef.mula_reload_visual(pemain, _durasi_reload, tangan)


func _proses_reload(pemain: Node2D, delta: float) -> void:
	_masa_reload = maxf(0.0, _masa_reload - delta)
	if _masa_reload > 0.0:
		return
	var tangan_semasa: String = ""
	if _indeks_reload >= 0 and _indeks_reload < _senarai_reload.size():
		tangan_semasa = str(_senarai_reload[_indeks_reload])
	if tangan_semasa != "":
		GunAutoFireRef.hentikan_ikon_reload(pemain, tangan_semasa)
	_indeks_reload += 1
	if _indeks_reload < _senarai_reload.size():
		_masa_reload = _durasi_reload
		_mula_giliran_reload(pemain, str(_senarai_reload[_indeks_reload]))
		return
	_dalam_reload = false
	_senarai_reload = []
	_indeks_reload = 0
	_masa_reload = 0.0
	GunAutoFireRef.hentikan_semua_ikon_reload(pemain)
	for nama in ["Pistol", "PistolKiri"]:
		var nod = pemain.get_node_or_null(nama)
		if nod != null and nod.has_method("_set_disembunyi_reload"):
			nod.call("_set_disembunyi_reload", false)
		if nod != null and nod.has_method("_set_status_reload"):
			nod.call("_set_status_reload", false)


func _tembak_pistol(pemain: Node2D, nod: Node2D, sasaran: Node2D) -> bool:
	if sasaran == null or not is_instance_valid(sasaran):
		return false
	if nod == null or not is_instance_valid(nod):
		return false
	var asal: Vector2 = nod.global_position
	if nod.has_method("posisi_muncung"):
		var pm = nod.call("posisi_muncung")
		if pm is Vector2:
			asal = pm as Vector2
	var tangan: String = str(nod.get("_tangan_tetap"))
	if tangan != "left_hand" and tangan != "right_hand":
		tangan = _tangan_tetap if _tangan_tetap != "" else "right_hand"
	if not SuluhanRef.tembakan_boleh_mengenai(pemain, sasaran, tangan):
		return false
	var data_gun: Dictionary = DurabilityRef.data_alat(pemain, tangan)
	if data_gun.is_empty() or str(data_gun.get("id", "")) != ID_PISTOL \
			or DurabilityRef.nilai(data_gun) <= 0:
		return false
	if NetworkManager.aktif:
		var id_musuh: int = int(sasaran.get_meta("id_server", sasaran.get_meta("id_net", 0)))
		if id_musuh <= 0:
			return false
		NetworkManager.send({
			"type": "gun_shot",
			"id_musuh": id_musuh,
			"dx": asal.x,
			"dy": asal.y,
			"tangan": tangan,
		})
	else:
		if GunAutoFireRef.tembak_sp(pemain, sasaran, nod) == null:
			return false
		# SP sahaja: MP dikurangkan sekali oleh server melalui gun_shot.
		DurabilityRef.kurangkan_alat(pemain, tangan, 1)
	Sfx.mainkan_di("tembakan", asal, -7.0)
	return true


func _tembak_auto(pemain: Node2D, sasaran: Node2D) -> void:
	if _tembak_pistol(pemain, self, sasaran):
		_kitar_peluru += 1
		_masa_cooldown = GunAutoFireRef.COOLDOWN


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
		var kiri: bool = _tangan_tetap == "left_hand"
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
		var kiri_lalai: bool = _tangan_tetap == "left_hand"
		var anchor_lalai: Vector2
		if angkasa:
			anchor_lalai = ANCHOR_KIRI_ANGKASA if kiri_lalai else ANCHOR_ANGKASA
		else:
			anchor_lalai = ANCHOR_KIRI_BASE if kiri_lalai else ANCHOR_BASE
		var ofset_lalai: Vector2 = spr.offset if spr != null else Vector2.ZERO
		position = (anchor_lalai + ofset_lalai).rotated(sumber.rotation) * scale.x
	# Auto-aim: setiap pistol menghala tepat ke sasaran tangan sendiri.
	if _sasaran != null and is_instance_valid(_sasaran) and _sasaran is Node2D:
		var ke_sasaran: Vector2 = pemain.to_local((_sasaran as Node2D).global_position) - position
		if ke_sasaran.length() > 0.001:
			rotation = ke_sasaran.angle()
	_kemas_lampu(pemain)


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
