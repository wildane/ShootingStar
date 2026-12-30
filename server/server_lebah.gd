extends "res://server/server_ikan_mayat.gd"

## Modul lebah/sarang/kapal server:
## - sarang lebah guna logik singleplayer SarangLebah (harvest, madu, ratu, habis)
## - state sarang/lebah/SeranganBalas dihantar melalui snapshot "musuh"
## - tembakan rail gun kapal multiplayer disahkan dan disimulasikan server.

const JARAK_TAMBAHAN_PEMAIN := 6.0
const JARAK_TEMBAK_KAPAL := 220.0
const SELA_TEMBAK_KAPAL := 1.0
const KECEPATAN_PELURU_KAPAL := 600.0
const JARAK_MAKS_PELURU_KAPAL := 460.0
const DAMAGE_PELURU_KAPAL := 1.0
const JARAK_HIT_PELURU_KAPAL := 10.0

var _id_sarang := 1
var _ship_peluru: Array = []
var _id_peluru_ship := 1
## Sengat jauh ratu yang sedang terbang: id -> {pos, luput}.
var _sengat_server: Dictionary = {}
var _id_sengat_server := 1

## Senarai state sarang untuk snapshot "musuh" (10 Hz). Klien memadankan
## dengan sarang tempatan mengikut posisi (seed dunia sama).
func _senarai_sarang() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in get_tree().get_nodes_in_group("SarangLebah"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_sarang)
			_id_sarang += 1
		var n2: Node2D = nod
		senarai.append({
			"id": int(nod.get_meta("id_net")),
			"x": n2.global_position.x,
			"y": n2.global_position.y,
			"madu": int(nod.get("madu")) if nod.get("madu") != null else 0,
			"marah": float(nod.get("marah")) if nod.get("marah") != null else 0.0,
			"ratu_keluar": bool(nod.get("ratu_keluar")) if nod.get("ratu_keluar") != null else false,
			"habis": bool(nod.get("habis")) if nod.get("habis") != null else false,
			"pasif": bool(nod.get("pasif")) if nod.get("pasif") != null else false,
			"masa_semua": float(nod.get("masa_respawn")) if nod.get("masa_respawn") != null else 0.0,
		})
	return senarai

## Siar sengat jauh ratu yang terbang di server sebagai cermin visual klien
## (scene SengatRatu yang sama, tiada collision/damage tempatan).
func _kemas_kini_sengat() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var wujud := {}
	for nod in get_tree().get_nodes_in_group("SengatRatu"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		var n2: Node2D = nod
		var id := int(nod.get_meta("id_sengat_net", 0))
		if id <= 0:
			id = _id_sengat_server
			_id_sengat_server += 1
			nod.set_meta("id_sengat_net", id)
			var mentah = nod.get("arah")
			var arah: Vector2 = mentah if mentah is Vector2 else Vector2.RIGHT
			if arah.length() > 0.001:
				arah = arah.normalized()
			_sengat_server[id] = {"pos": n2.global_position, "luput": false}
			_siar_kesan({
				"type": "kesan", "kesan": "ratu_sengat", "id": id,
				"x": n2.global_position.x, "y": n2.global_position.y,
				"dx": arah.x, "dy": arah.y,
				"kelajuan": float(nod.get("kelajuan")),
				"jarak_maksimum": float(nod.get("jarak_maksimum")),
				"hayat": float(nod.get("hayat")),
			})
		wujud[str(id)] = true
		var rek = _sengat_server.get(id)
		if rek == null:
			continue
		rek["pos"] = n2.global_position
		if not bool(rek.get("luput", false)) and bool(nod.get("sudah_kena")):
			rek["luput"] = true
			_siar_kesan({
				"type": "kesan", "kesan": "ratu_sengat_luput", "id": id,
				"x": n2.global_position.x, "y": n2.global_position.y,
				"kena": bool(nod.get("kena_badan")),
			})
	for id in _sengat_server.keys():
		if wujud.has(str(id)):
			continue
		var rek: Dictionary = _sengat_server[id]
		if not bool(rek.get("luput", false)):
			var pos: Vector2 = rek.get("pos", Vector2.ZERO)
			_siar_kesan({
				"type": "kesan", "kesan": "ratu_sengat_luput", "id": int(id),
				"x": pos.x, "y": pos.y, "kena": false,
			})
		_sengat_server.erase(id)

## State ancaman Husk (StorThreat) untuk klien: nilai rasmi server.
func _senarai_serangan() -> Dictionary:
	StorThreat.muat()
	return {
		"bunuh": int(StorThreat.bunuh),
		"masa": float(StorThreat.masa_serang),
	}

## ---- Simpan / muat biome + habitat (threat dan raider) ------------------
## State biome (Part 9) dan habitat (threat/raider wave) disimpan berasingan
## daripada fail modul lain supaya server pulih sepenuhnya selepas restart.
const FAIL_BIOME := "user://biome_server.json"
const FAIL_HABITAT := "user://habitat_server.json"
const SELANG_SIMPAN_HABITAT := 1.0
var _masa_simpan_habitat := 0.0

func _biome_server_nod() -> Node:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	for n in _dunia.get_tree().get_nodes_in_group("BiomeLebah"):
		if is_instance_valid(n) and _dunia.is_ancestor_of(n):
			return n
	return null

func _serangan_server_nod() -> Node:
	if _dunia == null or not is_instance_valid(_dunia):
		return null
	return _dunia.get_node_or_null("SeranganBalas")

func _muat_biome() -> void:
	var biome := _biome_server_nod()
	if biome == null or not biome.has_method("pakai_data_simpan_server"):
		return
	if not FileAccess.file_exists(FAIL_BIOME):
		return
	var f := FileAccess.open(FAIL_BIOME, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	biome.call("pakai_data_simpan_server", data)
	print("[Server] Biome lebah dimuatkan dari simpanan")

func _simpan_biome() -> void:
	var biome := _biome_server_nod()
	if biome == null or not biome.has_method("data_simpan_server"):
		return
	var data = biome.call("data_simpan_server")
	if typeof(data) != TYPE_DICTIONARY:
		return
	var f := FileAccess.open(FAIL_BIOME, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _muat_habitat() -> void:
	StorThreat.muat()
	if FileAccess.file_exists(FAIL_HABITAT):
		var f := FileAccess.open(FAIL_HABITAT, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				var threat = data.get("threat", null)
				if typeof(threat) == TYPE_DICTIONARY:
					StorThreat.pakai_data_simpanan(threat)
				var serangan := _serangan_server_nod()
				var raider = data.get("raider", null)
				if serangan != null and serangan.has_method("muat_data_save") and typeof(raider) == TYPE_DICTIONARY:
					serangan.call("muat_data_save", raider)
				print("[Server] Habitat dimuatkan (threat %d%%, masa %.1f)" % [StorThreat.peratus(), StorThreat.masa_serang])
				return
	print("[Server] Habitat dimulakan (threat %d%%, masa %.1f)" % [StorThreat.peratus(), StorThreat.masa_serang])

func _simpan_habitat() -> void:
	var serangan := _serangan_server_nod()
	var raider_data: Dictionary = {}
	if serangan != null and serangan.has_method("dapatkan_data_save"):
		var d = serangan.call("dapatkan_data_save")
		if typeof(d) == TYPE_DICTIONARY:
			raider_data = d
	var data := {
		"threat": StorThreat.data_simpanan(),
		"raider": raider_data,
	}
	var f := FileAccess.open(FAIL_HABITAT, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	StorThreat.simpan()

func _tick_habitat(delta: float) -> void:
	_masa_simpan_habitat += delta
	if _masa_simpan_habitat >= SELANG_SIMPAN_HABITAT:
		_masa_simpan_habitat = 0.0
		_simpan_biome()
		_simpan_habitat()

func _cari_sarang_server(id_sarang: int) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia) or id_sarang <= 0:
		return null
	for nod in get_tree().get_nodes_in_group("SarangLebah"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if bool(nod.get_meta("dari_server", false)):
			continue
		if int(nod.get_meta("id_net", 0)) != id_sarang:
			continue
		return nod as Node2D
	return null

func _jarak_sarang_server(sarang: Node2D) -> float:
	var bentuk := sarang.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if bentuk != null and bentuk.shape is CircleShape2D:
		return (bentuk.shape as CircleShape2D).radius + JARAK_TAMBAHAN_PEMAIN
	return 44.0 + JARAK_TAMBAHAN_PEMAIN

## Reset sentuhan sarang bila pemain bergerak jauh, supaya sentuhan seterusnya
## memberi ketukan pertama serta-merta (sama seperti singleplayer).
func _reset_sarang_jika_jauh(id: int) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	var id_sarang := int(klien.get("sarang_id", 0))
	if id_sarang <= 0:
		return
	var sarang := _cari_sarang_server(id_sarang)
	if sarang == null:
		klien["sarang_id"] = 0
		klien["sarang_masa"] = 0.0
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos.distance_to(sarang.global_position) > _jarak_sarang_server(sarang):
		klien["sarang_id"] = 0
		klien["sarang_masa"] = 0.0

## Klien minta harvest sarang. Server semak jarak, sela, status pemain dan
## jalankan SarangLebah.harvest() singleplayer. Bila madu habis, 3 drop
## (DropComponent yang sama) dipilih dan diberi kepada penghabis.
func _lombong_sarang(id_klien: int, id_sarang: int) -> void:
	if not _klien.has(id_klien) or id_sarang <= 0:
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
	var sarang := _cari_sarang_server(id_sarang)
	if sarang == null or bool(sarang.get("habis")):
		return
	if SuluhanRef.server_tolak_aksi_gelap(self, id_klien, "harvest", sarang.global_position, sarang as Node):
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos.distance_to(sarang.global_position) > _jarak_sarang_server(sarang):
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var guna_alat: bool = _klien_slot_alat_untuk_aksi(id_klien, "harvest") != ""
	var sela := 1.0
	if sarang.get("sela_harvest") != null:
		sela = maxf(float(sarang.get("sela_harvest")), 0.1)
	sela = EquipSenjataRef.sela_aksi(sela, guna_alat)
	if int(klien.get("sarang_id", 0)) == id_sarang:
		if sekarang - float(klien.get("sarang_masa", 0.0)) < sela:
			return
	var habis_sebelum := bool(sarang.get("habis"))
	if not sarang.has_method("harvest"):
		return
	if guna_alat:
		_dur_turun_alat_tangan(id_klien, "item_0044", 1)
	sarang.call("harvest")
	if not is_instance_valid(sarang):
		return
	klien["sarang_id"] = id_sarang
	klien["sarang_masa"] = sekarang
	var habis_baru := (not habis_sebelum) and bool(sarang.get("habis"))
	var pos_sarang: Vector2 = sarang.global_position
	_siar_kesan({
		"type": "kesan", "kesan": "sarang_harvest",
		"id": id_sarang,
		"x": pos_sarang.x, "y": pos_sarang.y,
		"madu": int(sarang.get("madu")),
		"marah": float(sarang.get("marah")),
		"ratu_keluar": bool(sarang.get("ratu_keluar")),
		"habis": bool(sarang.get("habis")),
		"pasif": bool(sarang.get("pasif")),
		"masa_semua": float(sarang.get("masa_respawn")),
		"habis_baru": habis_baru,
		"oleh": id_klien,
		"sela_harvest": sela,
		"alat": guna_alat,
	})
	if habis_baru:
		var ada_drop := false
		var jumlah_drop: int = EquipSenjataRef.jumlah_drop_untuk_aksi(3, guna_alat)
		for i in jumlah_drop:
			var drop: Dictionary = call("_pilih_drop_server", sarang)
			if drop.is_empty():
				continue
			ada_drop = true
			_inventori_tambah(email, drop, 1)
			_hantar(id_klien, {
				"type": "drop", "item": drop, "jumlah": 1,
				"id": id_sarang, "x": pos_sarang.x, "y": pos_sarang.y,
			})
		if ada_drop:
			_hantar_inventori(id_klien)
	_hantar_musuh()

## Butang Ready menu threat di klien: server yang lancarkan gelombang.
func _serangan_ready(id_klien: int) -> void:
	if not _klien.has(id_klien):
		return
	var klien: Dictionary = _klien[id_klien]
	if not bool(klien.get("siap", false)):
		return
	var email := _email_klien(id_klien)
	if email == "":
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var serangan := _dunia.get_node_or_null("SeranganBalas")
	if serangan != null and serangan.has_method("lancar_sekarang"):
		serangan.call("lancar_sekarang")
	_hantar_musuh()

## ---- Tembakan rail gun kapal (server-authoritative) -----------------------

func _ship_line_of_sight(id_klien: int, musuh: Node2D) -> bool:
	if _dunia == null or not is_instance_valid(_dunia):
		return false
	if not _klien.has(id_klien):
		return false
	var pos: Vector2 = _klien[id_klien].get("pos", Vector2.ZERO)
	var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(pos, musuh.global_position)
	q.collision_mask = 2 | 128 | 1
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kecuali: Array[RID] = []
	var proksi = _proksi_pemain.get(str(id_klien))
	if proksi != null and is_instance_valid(proksi) and proksi is CollisionObject2D:
		kecuali.append((proksi as CollisionObject2D).get_rid())
	q.exclude = kecuali
	var hasil: Dictionary = space.intersect_ray(q)
	if hasil.is_empty():
		return true
	var collider = hasil.get("collider")
	if collider == musuh:
		return true
	if collider is Node and musuh.is_ancestor_of(collider):
		return true
	return false

func _ship_shot(id_klien: int, data: Dictionary) -> void:
	# Modul kapal authoritatif (server_kapal.gd) mengendalikan tembakan kapal
	# berdasarkan keadaan kapal server. Panggil dinamik supaya modul ini kekal
	# boleh dikompil sendiri.
	if has_method("_kapal_ship_shot"):
		call("_kapal_ship_shot", id_klien, data)
		return
	if not _klien.has(id_klien):
		return
	var klien: Dictionary = _klien[id_klien]
	if not bool(klien.get("siap", false)):
		return
	var email := _email_klien(id_klien)
	if email == "":
		return
	if not bool(klien.get("pos_dihantar", false)):
		return
	if not bool(klien.get("dalam_kapal", false)):
		return
	var v := _vital_email(email)
	if bool(v.get("mati", false)):
		return
	var id_musuh := int(data.get("id", 0))
	var musuh := _cari_musuh_node(id_musuh)
	if musuh == null or not (musuh is Node2D):
		return
	var musuh2d := musuh as Node2D
	var pos_pemain: Vector2 = klien.get("pos", Vector2.ZERO)
	if pos_pemain.distance_to(musuh2d.global_position) > JARAK_TEMBAK_KAPAL:
		return
	var kini := Time.get_ticks_msec() / 1000.0
	if kini < float(klien.get("ship_cooldown", 0.0)):
		return
	if not _ship_line_of_sight(id_klien, musuh2d):
		return
	klien["ship_cooldown"] = kini + SELA_TEMBAK_KAPAL
	var asal: Array = []
	var mentah = data.get("asal", [])
	if typeof(mentah) == TYPE_ARRAY:
		for a in mentah:
			if typeof(a) == TYPE_ARRAY and a.size() >= 2 and asal.size() < 2:
				asal.append(Vector2(float(a[0]), float(a[1])))
	if asal.is_empty():
		asal.append(pos_pemain)
	var indeks := 0
	for titik in asal:
		var pid := _id_peluru_ship
		_id_peluru_ship += 1
		var mula: Vector2 = titik
		var arah: Vector2 = musuh2d.global_position - mula
		if arah.length() <= 0.001:
			arah = Vector2.RIGHT
		arah = arah.normalized()
		_ship_peluru.append({
			"pid": pid, "owner": str(id_klien), "musuh": id_musuh, "index": indeks,
			"pos": mula, "mula": mula, "speed": KECEPATAN_PELURU_KAPAL,
			"max_range": JARAK_MAKS_PELURU_KAPAL, "jarak": 0.0,
			"damage": DAMAGE_PELURU_KAPAL, "arah": arah, "rot": arah.angle(),
		})
		_siar_kesan({
			"type": "kesan", "kesan": "ship_shot",
			"pid": pid, "owner": str(id_klien), "musuh": id_musuh, "index": indeks,
			"dx": mula.x, "dy": mula.y,
			"mx": musuh2d.global_position.x, "my": musuh2d.global_position.y,
			"rot": arah.angle(),
		})
		indeks += 1
	# Bunyi tembakan kapal: pemilik sudah mainkan tempatan, klien lain dengar.
	siar_bunyi("kapal_tembak", pos_pemain, -9.0, 1.0, true, id_klien)

func _hantar_ship_peluru_pos(p: Dictionary) -> void:
	var pos: Vector2 = p["pos"]
	_siar_kesan({"type": "kesan", "kesan": "ship_peluru", "pid": int(p["pid"]),
		"x": pos.x, "y": pos.y, "rot": float(p.get("rot", 0.0))})

func _hantar_ship_luput(p: Dictionary) -> void:
	_siar_kesan({"type": "kesan", "kesan": "ship_luput", "pid": int(p["pid"])})

## Musuh hidup daripada collider hasil ray peluru kapal (badan sendiri atau
## induk dalam kumpulan musuh). Pulang null bila collider itu dinding/meteorit.
func _musuh_dari_collider_kapal(collider: Variant) -> Node2D:
	if collider == null or not (collider is Node):
		return null
	var nod := collider as Node
	if not _nod_musuh_hidup(nod):
		var induk := nod.get_parent()
		if induk != null and _nod_musuh_hidup(induk):
			nod = induk
		else:
			return null
	return nod as Node2D

## Peluru rail gun bergerak LURUS ikut arah muncung yang ditetapkan semasa
## ditembak (sama seperti singleplayer). Tidak lagi membelok mengejar musuh,
## jadi arah dan putaran visual sama di semua klien.
func _tick_ship_peluru(delta: float) -> void:
	if _ship_peluru.is_empty():
		return
	var i := 0
	while i < _ship_peluru.size():
		var p: Dictionary = _ship_peluru[i]
		var musuh := _cari_musuh_node(int(p["musuh"]))
		if musuh == null or not (musuh is Node2D):
			_hantar_ship_luput(p)
			_ship_peluru.remove_at(i)
			continue
		var musuh2d := musuh as Node2D
		var pos: Vector2 = p["pos"]
		var arah: Vector2 = p.get("arah", Vector2.RIGHT)
		if arah.length() <= 0.001:
			arah = Vector2.RIGHT
		arah = arah.normalized()
		p["arah"] = arah
		p["rot"] = arah.angle()
		var baki := float(p["max_range"]) - float(p["jarak"])
		if baki <= 0.001:
			_hantar_ship_luput(p)
			_ship_peluru.remove_at(i)
			continue
		var langkah := minf(float(p["speed"]) * delta, baki)
		if langkah <= 0.0:
			i += 1
			continue
		var next_pos := pos + arah * langkah
		# Ray yang sama seperti peluru SP (mask 2|8|128 = dinding, meteorit,
		# musuh). Musuh yang terkena terus cedera; dinding/meteorit hentikan
		# peluru. Sebelum ini musuh (layer 128) disalah anggap dinding dan
		# peluru hilang tanpa damage, manakala meteorit (layer 8) ditembusi.
		if _dunia != null and is_instance_valid(_dunia):
			var space: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
			if space != null:
				var q := PhysicsRayQueryParameters2D.create(pos, next_pos)
				q.collision_mask = 2 | 8 | 128
				q.collide_with_bodies = true
				q.collide_with_areas = false
				var kecuali: Array[RID] = []
				var kid := int(p.get("kapal", 0))
				var semua = get("_kapal_nod")
				if kid > 0 and typeof(semua) == TYPE_DICTIONARY and semua.has(kid):
					var nod = semua[kid]
					if nod != null and is_instance_valid(nod) and nod is CollisionObject2D:
						kecuali.append((nod as CollisionObject2D).get_rid())
				if not kecuali.is_empty():
					q.exclude = kecuali
				var hasil: Dictionary = space.intersect_ray(q)
				if not hasil.is_empty():
					var hit_pos: Vector2 = hasil.get("position", next_pos)
					p["pos"] = hit_pos
					_hantar_ship_peluru_pos(p)
					var kena := _musuh_dari_collider_kapal(hasil.get("collider", null))
					if kena != null:
						var id_kena := int(kena.get_meta("id_net", 0))
						if id_kena > 0:
							p["musuh"] = id_kena
						_ship_peluru_hit(p, kena)
					else:
						_hantar_ship_luput(p)
					_ship_peluru.remove_at(i)
					continue
		# Peluru lurus: kena hanya bila sasaran berada pada garisan peluru.
		var seg := next_pos - pos
		var panjang2 := seg.length_squared()
		var t := 0.0
		if panjang2 > 0.000001:
			t = clampf((musuh2d.global_position - pos).dot(seg) / panjang2, 0.0, 1.0)
		var titik_terdekat := pos + seg * t
		if titik_terdekat.distance_to(musuh2d.global_position) <= JARAK_HIT_PELURU_KAPAL:
			p["pos"] = titik_terdekat
			_hantar_ship_peluru_pos(p)
			_ship_peluru_hit(p, musuh2d)
			_ship_peluru.remove_at(i)
			continue
		p["pos"] = next_pos
		p["jarak"] = float(p["jarak"]) + langkah
		if float(p["jarak"]) >= float(p["max_range"]) - 0.001:
			_hantar_ship_peluru_pos(p)
			_hantar_ship_luput(p)
			_ship_peluru.remove_at(i)
			continue
		_hantar_ship_peluru_pos(p)
		i += 1

func _ship_peluru_hit(p: Dictionary, musuh: Node2D) -> void:
	var damage := float(p["damage"])
	var bunyi_senyap: Array = ["letupan"] if _jenis_mati_sama(_jenis_musuh(musuh)) else []
	_dengan_bunyi_senyap(bunyi_senyap, func():
		if musuh.has_method("take_damage"):
			musuh.call("take_damage", damage)
		elif musuh.get_node_or_null("HealthComponent") != null:
			var hc: Node = musuh.get_node("HealthComponent")
			if hc.has_method("take_damage"):
				hc.call("take_damage", damage)
	)
	if is_instance_valid(musuh):
		_catat_drop_musuh(int(str(p.get("owner", "0"))), musuh)
	var sumber_hp: Node = musuh
	if not ("hp" in musuh) and musuh.get_node_or_null("HealthComponent") != null:
		sumber_hp = musuh.get_node("HealthComponent")
	var hp_sekarang: int = int(sumber_hp.get("hp")) if ("hp" in sumber_hp) else 0
	var hp_maks: int = int(sumber_hp.get("max_hp")) if ("max_hp" in sumber_hp) else 0
	var pos := musuh.global_position
	_siar_kesan({
		"type": "kesan", "kesan": "ship_hit",
		"pid": int(p["pid"]), "owner": str(p["owner"]), "musuh": int(p["musuh"]),
		"x": pos.x, "y": pos.y, "mx": pos.x, "my": pos.y,
		"index": int(p["index"]), "damage": damage,
		"hp": hp_sekarang, "max_hp": hp_maks,
	})
