extends "res://server/server_musuh.gd"

const BentukLombongMayat := preload("res://scene/meteorite/bentuk_lombong.gd")
const JEJARI_BADAN_PEMAIN_SERVER: float = 6.0

## Modul mayat server: kemas kini, senarai, harvest dan respawn.
## Semua mayat MayatMob (GalaxyFish, Husk, Raider, Boss, semua Lebah) guna
## logik singleplayer yang sama.

## Cari mayat milik server ikut id_mayat.
func _cari_mayat_server(id_mayat: int) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia) or id_mayat <= 0:
		return null
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_server(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if _pastikan_id_mayat(nod) != id_mayat:
			continue
		if _mayat_telah_luput(nod as Node2D):
			return null
		return nod as Node2D
	return null

## Sentuh pemain dengan mayat guna bentuk + margin detection yang sama
## dengan singleplayer/mining (jejari badan 6 px + JIDAR_DETEKSI 8 px).
func _dalam_jidar_harvest_server(pos: Vector2, nod: Node2D) -> bool:
	return BentukLombongMayat.dalam_jidar_lombong_dari(pos, JEJARI_BADAN_PEMAIN_SERVER, nod)

## Reset sentuhan mayat pemain bila dia bergerak jauh dari mayat, supaya
## menyentuh semula memberi ketukan pertama serta-merta macam singleplayer.
func _reset_mayat_jika_jauh(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var id_mayat := int(klien.get("mayat_id", 0))
	if id_mayat <= 0:
		return
	var mayat := _cari_mayat_server(id_mayat)
	if mayat == null:
		klien["mayat_id"] = 0
		klien["mayat_masa"] = 0.0
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if not _dalam_jidar_harvest_server(pos, mayat):
		klien["mayat_id"] = 0
		klien["mayat_masa"] = 0.0

## Klien minta harvest mayat. Server semak jarak, masa antara ketukan, baki
## harvest dan status pemain ikut logik singleplayer (MayatMob). Setiap
## ketukan sah tolak baki, siar kesan ketuk, pilih drop ikut DropComponent
## dan simpan dalam inventori pemain.
func _lombong_mayat(id_klien: int, id_mayat: int) -> void:
	if not _klien.has(id_klien) or id_mayat <= 0:
		return
	if not _klien_boleh_aksi_tangan(id_klien, "harvest"):
		return
	var klien: Dictionary = _klien[id_klien]
	if not bool(klien.get("siap", false)):
		return
	var email := _email_klien(id_klien)
	if email == "":
		return
	if not bool(klien.get("pos_dihantar", false)):
		return
	if bool(klien.get("dalam_kapal", false)):
		return
	var vital: Dictionary = _vital_email(email)
	if bool(vital.get("mati", false)):
		return
	var mayat := _cari_mayat_server(id_mayat)
	if mayat == null:
		return
	if SuluhanRef.server_tolak_aksi_gelap(self, id_klien, "harvest", mayat.global_position, mayat as Node):
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if not _dalam_jidar_harvest_server(pos, mayat):
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var guna_alat: bool = _klien_slot_alat_untuk_aksi(id_klien, "harvest") != ""
	var sela := 1.0
	if mayat.get("sela_harvest") != null:
		sela = maxf(float(mayat.get("sela_harvest")), 0.1)
	sela = EquipSenjataRef.sela_aksi(
		sela / clampf(_skill_darab_email(email, "harvest_speed"), 0.2, 2.0), guna_alat)
	if int(klien.get("mayat_id", 0)) == id_mayat:
		var masa_lepas := sekarang - float(klien.get("mayat_masa", 0.0))
		if masa_lepas < sela:
			return
	var baki_sebelum := 0
	if mayat.has_method("baki_harvest"):
		baki_sebelum = int(mayat.call("baki_harvest"))
	elif mayat.get("jumlah_harvest") != null:
		baki_sebelum = int(mayat.get("jumlah_harvest"))
	if baki_sebelum <= 0:
		return
	var drop: Dictionary = call("_pilih_drop_server", mayat)
	var racun := 0
	if mayat.get("racun_ketuk") != null:
		racun = maxi(int(mayat.get("racun_ketuk")), 0)
	if not mayat.has_method("harvest_server"):
		return
	if guna_alat:
		_dur_turun_alat_tangan(id_klien, "item_0044", 1)
	# Bunyi "lombong" dan "pecah" sudah dimainkan klien melalui kesan mayat_harvest.
	_dengan_bunyi_senyap(["lombong", "pecah"], func(): mayat.call("harvest_server"))
	klien["mayat_id"] = id_mayat
	klien["mayat_masa"] = sekarang
	var baki_baru := maxi(baki_sebelum - 1, 0)
	if mayat.has_method("baki_harvest"):
		baki_baru = int(mayat.call("baki_harvest"))
	_skill_catat_klien(id_klien, "harvest", 1)
	var pos_mayat: Vector2 = mayat.global_position
	_siar_kesan({
		"type": "kesan", "kesan": "mayat_harvest",
		"id": id_mayat, "baki": baki_baru,
		"x": pos_mayat.x, "y": pos_mayat.y,
		"oleh": id_klien, "sela_harvest": sela, "alat": guna_alat,
	})
	if not drop.is_empty():
		var jumlah_h: int = 1
		jumlah_h += SkillRef.bilangan_drop_bonus(_skill_nilai_email(email, "hunting_drop"), randf()) - 1
		jumlah_h += SkillRef.bilangan_drop_bonus(_skill_nilai_email(email, "harvest_yield"), randf()) - 1
		jumlah_h = EquipSenjataRef.jumlah_drop_untuk_aksi(jumlah_h, guna_alat)
		_inventori_tambah(email, drop, jumlah_h)
		_hantar_inventori(id_klien)
		_hantar(id_klien, {
			"type": "drop", "item": drop, "jumlah": jumlah_h, "id": id_mayat,
			"x": pos_mayat.x, "y": pos_mayat.y, "dari_mayat": true,
		})
	# Mayat beracun: setiap ketukan sah cedera pemain melalui logik vital
	# mob yang sama (_on_proksi_kerosakan), termasuk perisai, durability gear
	# dan kesan kerosakan kepada klien. Server yang kira, klien tidak kira sendiri.
	if racun > 0:
		_vital_aksi(id_klien, {"aksi": "kerosakan", "jumlah": float(racun)}, true)
		if has_method("_kemas_kini_proksi_pemain"):
			call("_kemas_kini_proksi_pemain")

## Ikan Galaxy yang mula mati: siar peristiwa mula mati sekali kepada semua
## klien dengan posisi, rotasi dan arah renang terakhir yang sama dengan
## animasi server. Server sendiri terus jalankan play_death_sequence().
func _kemas_kini_ikan_mati() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("enemy"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _jenis_mati_sama(_jenis_musuh(nod)):
			continue
		if not _benar(nod.get("is_dying")):
			continue
		if nod.has_meta("mati_event_dihantar"):
			continue
		nod.set_meta("mati_event_dihantar", true)
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var id := int(nod.get_meta("id_net"))
		var pos: Vector2 = nod.global_position
		var rot: float = nod.global_rotation
		var arah := Vector2.RIGHT
		var anim = nod.get_meta("mati_anim", {})
		if typeof(anim) == TYPE_DICTIONARY:
			if anim.has("pos_awal"):
				pos = anim["pos_awal"]
			if anim.has("rot_awal"):
				rot = float(anim["rot_awal"])
			if anim.has("arah") and anim["arah"] is Vector2:
				arah = anim["arah"]
		var max_hp := 5
		var hc := nod.get_node_or_null("HealthComponent")
		if hc != null and "max_hp" in hc:
			max_hp = int(hc.get("max_hp"))
		_siar_kesan({
			"type": "kesan", "kesan": "ikan_mati_mula",
			"id": id, "x": pos.x, "y": pos.y, "rot": rot,
			"arah_x": arah.x, "arah_y": arah.y, "max_hp": max_hp,
		})

func _ialah_mayat_server(nod: Node) -> bool:
	return nod.has_method("harvest_server") and nod.has_method("baki_harvest")

func _pastikan_id_mayat(nod: Node2D) -> int:
	if not nod.has_meta("id_mayat"):
		nod.set_meta("id_mayat", _id_mayat)
		_id_mayat += 1
		nod.set_meta("milik_server", true)
	if not nod.has_meta("posisi_asas"):
		nod.set_meta("posisi_asas", nod.global_position)
	if not nod.has_meta("rotasi_asas"):
		nod.set_meta("rotasi_asas", nod.global_rotation)
	if not nod.has_meta("masa_mula_server"):
		nod.set_meta("masa_mula_server", Time.get_ticks_msec() / 1000.0)
	return int(nod.get_meta("id_mayat"))

func _masa_luput_mayat(nod: Node2D) -> float:
	if nod.get("masa_despawn") != null:
		var masa := float(nod.get("masa_despawn"))
		if masa > 0.0:
			return masa
	return MASA_LUPA_MAYAT

func _mayat_telah_luput(nod: Node2D) -> bool:
	var mula := float(nod.get_meta("masa_mula_server", Time.get_ticks_msec() / 1000.0))
	return Time.get_ticks_msec() / 1000.0 - mula >= _masa_luput_mayat(nod)

## Data rupa sprite mayat untuk klien: tekstur, bingkai, flip, offset, putaran
## dan skala. Mayat beranimasi (Lebah) hanya perlukan offset/putaran/skala
## kerana scene klien sudah ada lembaran animasinya sendiri.
func _data_rupa_mayat(nod: Node2D) -> Dictionary:
	var sprite := nod.get_node_or_null("Sprite2D") as Sprite2D
	if sprite == null:
		return {}
	var laluan_tekstur := ""
	if sprite.texture != null:
		laluan_tekstur = str(sprite.texture.resource_path)
	var radius := 0.0
	var bentuk := nod.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		radius = (bentuk.shape as CircleShape2D).radius
	return {
		"tekstur": laluan_tekstur,
		"hframes": sprite.hframes, "vframes": sprite.vframes, "frame": sprite.frame,
		"flip_h": sprite.flip_h, "flip_v": sprite.flip_v,
		"offset_x": sprite.offset.x, "offset_y": sprite.offset.y,
		"rot": sprite.rotation,
		"skala_x": sprite.scale.x, "skala_y": sprite.scale.y,
		"radius": radius,
	}

## Data penuh satu mayat untuk snapshot dunia dan kesan mayat_muncul.
func _data_mayat_server(n2: Node2D) -> Dictionary:
	var id := _pastikan_id_mayat(n2)
	var pos: Vector2 = n2.get_meta("posisi_asas", n2.global_position)
	var rot: float = float(n2.get_meta("rotasi_asas", n2.global_rotation))
	var baki := 0
	if n2.has_method("baki_harvest"):
		baki = int(n2.call("baki_harvest"))
	elif n2.get("jumlah_harvest") != null:
		baki = int(n2.get("jumlah_harvest"))
	var sela := 1.0
	if n2.get("sela_harvest") != null:
		sela = float(n2.get("sela_harvest"))
	return {
		"id": id, "x": pos.x, "y": pos.y, "rot": rot,
		"jumlah_harvest": int(n2.get("jumlah_harvest")) if n2.get("jumlah_harvest") != null else 0,
		"baki": baki, "sela_harvest": sela,
		"scene_path": str(n2.scene_file_path),
		"rupa": _data_rupa_mayat(n2),
	}

## Semua mayat yang dimiliki server dan masih ada di dunia (untuk klien
## yang join lewat atau reconnect).
func _senarai_mayat_server() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_server(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		var n2: Node2D = nod
		if _mayat_telah_luput(n2):
			continue
		senarai.append(_data_mayat_server(n2))
	return senarai

## Siar mayat baharu yang sudah muncul di server kepada semua klien.
func _kemas_kini_mayat_server() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_server(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		var n2: Node2D = nod
		var id := _pastikan_id_mayat(n2)
		if _mayat_diumumkan.has(id):
			continue
		_mayat_diumumkan[id] = true
		var data := _data_mayat_server(n2)
		data["type"] = "kesan"
		data["kesan"] = "mayat_muncul"
		_siar_kesan(data)

## Buang mayat yang sudah tamat masa_despawn (Husk 60 saat, mayat lain 300
## saat; lalai 300 saat jika 0). Timer dikira daripada `masa_mula_server` dan
## tidak reset bila mayat di-harvest atau disentuh.
func _kemas_kini_luput_mayat() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in get_tree().get_nodes_in_group("Mayat"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if not _ialah_mayat_server(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		var n2: Node2D = nod
		var id := _pastikan_id_mayat(n2)
		if not _mayat_telah_luput(n2):
			continue
		var pos: Vector2 = n2.get_meta("posisi_asas", n2.global_position)
		_siar_kesan({
			"type": "kesan", "kesan": "mayat_luput",
			"id": id, "x": pos.x, "y": pos.y,
		})
		_mayat_diumumkan.erase(id)
		n2.queue_free()
