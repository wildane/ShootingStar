extends "res://server/server_kapal.gd"


## Modul dunia server: proksi pemain, world, data dunia, meteorit dan drop.

var _bentuk_kapsul_pemain: CapsuleShape2D = null

## Kemas kini proksi pemain ber-HP pada posisi rasmi setiap klien hidup.
## Proksi berada dalam kumpulan "PemainServer" (GalaxyFish) dan "Player"
## (sasaran mob melalui SasaranPemain.cari, sama seperti single player).
## "DalamKapal" mengikut keadaan klien semasa memandu kapal.
func _kemas_kini_proksi_pemain() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var wujud := {}
	for id in _klien.keys():
		if not _klien.has(id):
			continue
		var klien: Dictionary = _klien[id]
		if str(klien.get("jenis_sambungan", "ws")) == "npc":
			continue
		if not bool(klien.get("siap", false)) or not bool(klien.get("pos_dihantar", false)):
			continue
		var email := _email_klien(id)
		if email == "":
			continue
		var v := _vital_email(email)
		if bool(v.get("mati", false)):
			continue
		var id_s := str(id)
		wujud[id_s] = true
		var nod = _proksi_pemain.get(id_s)
		if nod == null or not is_instance_valid(nod):
			nod = preload("res://server/proksi_pemain.gd").new()
			nod.name = "ProksiPemain_%s" % id_s
			nod.kerosakan.connect(_on_proksi_kerosakan.bind(int(id)))
			_dunia.add_child(nod)
			_proksi_pemain[id_s] = nod
		nod.global_position = klien.get("pos", Vector2.ZERO)
		if "id_lapisan_kawasan" in nod:
			nod.set("id_lapisan_kawasan", int(klien.get("id_lapisan_kawasan", 0)))
		if nod.has_method("pakai_kelajuan"):
			nod.call("pakai_kelajuan", _faktor_kelajuan_jetpack_klien(int(id)))
		if nod.has_method("pakai_hp"):
			nod.call("pakai_hp", int(v.get("hp", 1)), int(v.get("max_hp", HP_MAKS_LALAI)), bool(v.get("mati", false)))
		var dalam_kapal := bool(klien.get("dalam_kapal", false))
		if dalam_kapal and not nod.is_in_group("DalamKapal"):
			nod.add_to_group("DalamKapal")
		elif not dalam_kapal and nod.is_in_group("DalamKapal"):
			nod.remove_from_group("DalamKapal")
		# Sama seperti singleplayer: badan fizik pemain dimatikan semasa menaiki
		# kapal, jadi lendir/sengat kena kapal, bukan proksi pemain.
		var lapisan := 0 if dalam_kapal else 1
		if nod.collision_layer != lapisan:
			nod.collision_layer = lapisan
		if nod.collision_mask != 0:
			nod.collision_mask = 0
	for id_s in _proksi_pemain.keys():
		if not wujud.has(id_s):
			var n = _proksi_pemain[id_s]
			if n != null and is_instance_valid(n):
				n.queue_free()
			_proksi_pemain.erase(id_s)

## Badan pejal yang boleh menghalang pemain di server: proksi pemain lain
## dan kapal. Mob (termasuk Penghalang husk/raider) tidak termasuk kerana
## pemain boleh menembusi semua mob sama seperti SP. Dinding dan perabot
## tidak termasuk.
func _badan_pejal_pemain(c) -> bool:
	if c == null or not is_instance_valid(c) or not (c is Node):
		return false
	var n := c as Node
	if n.is_queued_for_deletion():
		return false
	# Hanya kapal yang menghalang; pemain/bot lain boleh bertindih.
	var kumpulan := ["Spaceship"]
	for k in kumpulan:
		if n.is_in_group(k):
			return true
	var ibu := n.get_parent()
	if ibu != null and is_instance_valid(ibu) and not ibu.is_queued_for_deletion():
		for k in kumpulan:
			if ibu.is_in_group(k):
				return true
	return false

## Multiplayer: semak sama ada posisi calon pemain bertindih dengan badan pejal
## lain. Proksi pemain sendiri dikecualikan; dinding diabaikan supaya gerakan
## biasa tidak tersekat.
func _pemain_pos_bertindih(pos: Vector2, id: int) -> bool:
	if _dunia == null or not is_instance_valid(_dunia) or not _dunia.is_inside_tree():
		return false
	var ruang: PhysicsDirectSpaceState2D = _dunia.get_world_2d().direct_space_state
	if ruang == null:
		return false
	if _bentuk_kapsul_pemain == null:
		_bentuk_kapsul_pemain = CapsuleShape2D.new()
		_bentuk_kapsul_pemain.radius = 6.0
		_bentuk_kapsul_pemain.height = 18.0
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = _bentuk_kapsul_pemain
	q.transform = Transform2D(0.0, pos)
	# Hanya kapal (2) yang menghalang; pemain/bot lain (1) diabaikan supaya
	# semua pemain boleh bertindih.
	q.collision_mask = 2
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var kecuali: Array[RID] = []
	var proksi = _proksi_pemain.get(str(id))
	if proksi != null and is_instance_valid(proksi) and proksi is CollisionObject2D:
		kecuali.append((proksi as CollisionObject2D).get_rid())
	q.exclude = kecuali
	var hasil: Array = ruang.intersect_shape(q, 32)
	for h in hasil:
		if _badan_pejal_pemain(h.get("collider", null)):
			return true
	return false

## Mob mencederakan proksi pemain di server: proses melalui logik vital
## single player (perisai -> HP -> auto-pulih) dan siar kesan luka kepada
## pemilik. Proksi diselaraskan semula supaya pemain mati terus diabaikan.
func _on_proksi_kerosakan(jumlah: float, id: int) -> void:
	if not _klien.has(id):
		return
	_vital_aksi(id, {"aksi": "kerosakan", "jumlah": jumlah}, true)
	_kemas_kini_proksi_pemain()

func _hantar_world() -> void:
	var players := {}
	for id in _klien.keys():
		var klien: Dictionary = _klien[id]
		if not klien["siap"]:
			continue
		if not klien["pos_dihantar"]:
			continue
		var p: Vector2 = klien["pos"]
		var paksa_snap: bool = Time.get_ticks_msec() <= int(klien.get("paksa_snap_hingga", 0))
		var email := _email_klien(id)
		var vp: Dictionary = _vital_email(email) if email != "" else {}
		var data_pemain: Dictionary = {
			"x": p.x, "y": p.y, "nama": str(klien["nama"]), "state": str(klien["state"]),
			"rot": float(klien.get("rot", 0.0)), "rot_visual": float(klien.get("rot_visual", 0.0)),
			"bergerak": bool(klien.get("bergerak", false)),
			"lombong": klien.get("lombong", {}),
			"dalam_kapal": bool(klien.get("dalam_kapal", false)),
			"perisai": _bilang_perisai(email),
			"cas": _sedang_dicas(int(id)),
			"jantina": str(klien.get("jantina", "lelaki")),
			"kepala": int(klien.get("kepala", 87)),
			"aurora": int(klien.get("aurora", 0)),
			"peralatan": klien.get("peralatan", {}),
			"tool_weapon": klien.get("tool_weapon", {}),
			"equip_dura": {"tool_weapon": klien.get("tool_weapon_dura", {}), "peralatan": klien.get("peralatan_dura", {})},
			"tool_weapon_upgrade": klien.get("tool_weapon_upgrade", {}),
			"senjata_aktif": str(klien.get("senjata_aktif", "")),
			"hunger": float(vp.get("hunger", 100.0)),
			"thirsty": float(vp.get("thirsty", 100.0)),
			"oxygen": float(vp.get("oxygen", 100.0)),
			"mati": bool(vp.get("mati", false)),
			"id_lapisan": int(klien.get("id_lapisan_kawasan", 0)),
		}
		if klien.has("gaya_rambut"):
			data_pemain["gaya_rambut"] = int(klien.get("gaya_rambut", 0))
		if klien.has("warna_kulit"):
			data_pemain["warna_kulit"] = int(klien.get("warna_kulit", 0))
		if klien.has("warna_rambut"):
			data_pemain["warna_rambut"] = int(klien.get("warna_rambut", 0))
		if paksa_snap:
			data_pemain["snap"] = true
		elif klien.has("paksa_snap_hingga"):
			_klien[id].erase("paksa_snap_hingga")
		players[str(id)] = data_pemain
	var data := {"type": "world", "players": players}
	_hantar_snapshot_semua(data)

## Kesan gate: hantar kedudukan lama dan baharu kepada semua klien supaya
## animasi teleport kelihatan di peranti lain.
func _hantar_kesan_gate(id: int, data: Dictionary) -> void:
	var kesan := {
		"type": "kesan",
		"kesan": "gate",
		"id": str(id),
		"x": float(data.get("x", 0.0)),
		"y": float(data.get("y", 0.0)),
		"nx": float(data.get("nx", 0.0)),
		"ny": float(data.get("ny", 0.0)),
	}
	for id_lain in _klien.keys():
		if _klien[id_lain]["siap"]:
			_hantar(id_lain, kesan)

## Senarai konsol dinding daripada spawner TheAquaHusk yang dimiliki server.
## Klien cermin senarai ini; server yang urus spawn/respawn dan pengambilan.
func _senarai_konsol_server() -> Array:
	var hasil: Array = []
	if _dunia == null or not is_instance_valid(_dunia) or not _dunia.is_inside_tree():
		return hasil
	var pokok := _dunia.get_tree()
	if pokok == null:
		return hasil
	for sp in pokok.get_nodes_in_group("BrokenWallConsoleSpawner"):
		if sp == null or not is_instance_valid(sp) or not sp.is_inside_tree():
			continue
		if sp != _dunia and not _dunia.is_ancestor_of(sp):
			continue
		if not sp.has_method("dapatkan_state_server"):
			continue
		var data = sp.call("dapatkan_state_server")
		if typeof(data) == TYPE_ARRAY:
			hasil.append_array(data)
	return hasil

## Snapshot objek dunia yang dimiliki server. Meteorit diberi id stabil
## supaya klien boleh spawn/buang mengikut keadaan server.
func _data_dunia() -> Dictionary:
	var meteorit: Array = []
	if _dunia != null and is_instance_valid(_dunia):
		var bekas := _dunia.get_node_or_null("MeteoriteSpawnerContainer")
		if bekas != null:
			for spawner in bekas.get_children():
				var kandungan := spawner.get_node_or_null("Container")
				if kandungan == null:
					continue
				for m in kandungan.get_children():
					if not is_instance_valid(m) or m.is_queued_for_deletion():
						continue
					if not (m is Node2D) or not m.is_in_group("Meteorit"):
						continue
					if not m.has_meta("id_net"):
						m.set_meta("id_net", _id_objek)
						_id_objek += 1
					var hp_nilai = m.get("hp")
					meteorit.append({
						"id": int(m.get_meta("id_net")),
						"x": (m as Node2D).global_position.x,
						"y": (m as Node2D).global_position.y,
						"rot": (m as Node2D).global_rotation,
						"hp": int(hp_nilai) if hp_nilai != null else 10,
					})
	return {
		"type": "dunia",
		"seed": _seed_dunia,
		"meteorit": meteorit,
		"konsol": _senarai_konsol_server(),
		"mayat": _senarai_mayat_server(),
	}

func _hantar_dunia() -> void:
	_hantar_snapshot_semua(_data_dunia())

## Klien melombong meteorit: server yang tentukan HP, pecah dan respawn.
## Setiap ketukan sah tolak 2 HP pada meteorit server. Klien pengirim
## dapat satu drop ikut komponen drop meteorit itu (atau tiada bila HP 0 /
## meteorit tiada / meteorit tiada drop).
## Klien NPC mesti berada dalam jarak sentuh meteorit di server. Pemain biasa
## sentiasa lulus (logik asal tidak berubah).
func _bot_dalam_jidar_lombong(id_klien: int, m: Node) -> bool:
	if not _klien_ialah_bot(id_klien):
		return true
	var pos_bot: Vector2 = _klien[id_klien].get("pos", Vector2.ZERO) if _klien.has(id_klien) else Vector2.ZERO
	var jejari: float = 6.0
	var npc_h = get("_npc_host")
	if npc_h != null and is_instance_valid(npc_h) and npc_h.has_method("pemain_npc"):
		var pn = npc_h.call("pemain_npc")
		if pn != null:
			jejari = BentukLombongRef.jejari_badan_pemain(pn)
	return BentukLombongRef.dalam_jidar_lombong_dari(pos_bot, jejari, m)

func _lombong_meteorit(id_klien: int, id_met: int) -> void:
	if not _klien_boleh_aksi_tangan(id_klien, "lombong"):
		return
	var guna_alat: bool = _klien_slot_alat_untuk_aksi(id_klien, "lombong") != ""
	if _dunia == null or not is_instance_valid(_dunia) or id_met <= 0:
		return
	var bekas := _dunia.get_node_or_null("MeteoriteSpawnerContainer")
	if bekas == null:
		return
	for spawner in bekas.get_children():
		var kandungan := spawner.get_node_or_null("Container")
		if kandungan == null:
			continue
		for m in kandungan.get_children():
			if not is_instance_valid(m) or m.is_queued_for_deletion():
				continue
			if int(m.get_meta("id_net", 0)) != id_met:
				continue
			# Klien NPC: server sahkan jarak sentuh sebenar sebelum melombong
			# supaya tiada ghost mine. Pemain biasa tidak berubah.
			if not _bot_dalam_jidar_lombong(id_klien, m as Node):
				return
			if SuluhanRef.server_tolak_aksi_gelap(self, id_klien, "lombong", (m as Node2D).global_position, m as Node):
				return
			var hp_sebelum := int(m.get("hp"))
			if hp_sebelum <= 0:
				return
			if guna_alat:
				_dur_turun_alat_tangan(id_klien, "item_0045", 1)
			# Posisi dunia objek diambil sebelum destroy() membuang nod; klien
			# perlukan x/y ini untuk meletakkan popup "+N" pada objek sebenar.
			var pos_met: Vector2 = (m as Node2D).global_position
			# Drop dipilih sebelum HP 0 (destroy() buang nod dari pokok).
			var em_met := _email_klien(id_klien)
			var drop := _pilih_drop_server(m, _skill_nilai_email(em_met, "prospecting_rare"), randf())
			# Bunyi "lombong" sudah dimainkan penghantar (tempatan) dan klien lain
			# (kesan lombong di bawah); "pecah" disiarkan oleh Sfx.
			_dengan_bunyi_senyap(["lombong"], func(): m.call("take_damage", false))
			# Siar kesan lombong kepada klien lain (bunyi + kesan ketukan).
			var kesan_met := {"type": "kesan", "kesan": "lombong", "id": id_met}
			for id_lain in _klien.keys():
				if id_lain == id_klien:
					continue
				if _klien[id_lain]["siap"]:
					_hantar(id_lain, kesan_met)
			if drop.is_empty():
				return
			var id_drop_skill := str(drop.get("id", ""))
			if id_drop_skill == "item_0004":
				_skill_catat_klien(id_klien, "prospect_rare", 1)
			var kunci_mine := ""
			if id_drop_skill == "item_0001":
				kunci_mine = "iron_ore"
			elif id_drop_skill == "item_0002":
				kunci_mine = "meteorite_ice"
			_skill_catat_klien(id_klien, "mine_ore", 1, kunci_mine)
			var jumlah_drop: int = EquipSenjataRef.jumlah_drop_untuk_aksi(1, guna_alat)
			# Server pemilik inventori: sebagai tambahan kpd drop, item juga
			# disimpan dalam inventori pemilik email (ikut join), kemudian
			# inventori baharu dihantar supaya paparan klien segerak.
			var email := _email_klien(id_klien)
			if email != "":
				_inventori_tambah(email, drop, jumlah_drop)
				_hantar_inventori(id_klien)
			_hantar(id_klien, {"type": "drop", "item": drop, "jumlah": jumlah_drop,
				"id": id_met, "x": pos_met.x, "y": pos_met.y,
				"dari_lombong": true})
			return

## Pilih satu item drop daripada DropComponent objek (jadual peratus sama
## seperti klien). Pulangkan {} bila objek tiada drop atau senarai kosong.
func _pilih_drop_server(objek: Node, peluang_rare: float = -1.0, roll_rare: float = -1.0) -> Dictionary:
	var komponen := objek.find_child("DropComponent", true, false)
	if komponen == null:
		return {}
	# Klien perlukan laluan ikon PNG yang sah, bukan objek tekstur (tidak
	# dapat dihantar dalam JSON). Ikon hanya diambil dari scene item sendiri.
	# (lihat _data_drop_server di bawah)
	var senarai = komponen.get("drop_scenes")
	if senarai == null or typeof(senarai) != TYPE_ARRAY or senarai.is_empty():
		return {}
	var peratus = komponen.get("drop_percentages")
	var jumlah: float = 0.0
	for i in senarai.size():
		jumlah += float(peratus[i]) if peratus != null and i < peratus.size() else 10.0
	var baling: float = randf() * jumlah
	var jalan: float = 0.0
	var pilih: PackedScene = null
	for i in senarai.size():
		jalan += float(peratus[i]) if peratus != null and i < peratus.size() else 10.0
		if baling <= jalan:
			pilih = senarai[i]
			break
	if pilih == null:
		pilih = senarai[0]
	if pilih == null:
		return {}
	if peluang_rare > 0.0 and clampf(roll_rare if roll_rare >= 0.0 else randf(), 0.0, 1.0) < clampf(peluang_rare, 0.0, 1.0):
		var pilih_rare: PackedScene = null
		for sc in senarai:
			if sc == null:
				continue
			var uji = sc.instantiate()
			if uji == null:
				continue
			var id_uji := str(uji.get("id_barang"))
			uji.free()
			if id_uji == "item_0004":
				pilih_rare = sc
				break
		if pilih_rare != null:
			pilih = pilih_rare
	var barang = pilih.instantiate()
	if barang == null:
		return {}
	var data := _data_drop_server(barang, pilih.resource_path)
	barang.free()
	if data["id"] == "" or data["id"] == "<null>":
		return {}
	return data

func _data_drop_server(barang: Node, laluan_scene: String) -> Dictionary:
	var ikon_tex = barang.get("ikon_barang")
	var ikon_path := ""
	if ikon_tex is Texture2D:
		var rp: String = (ikon_tex as Texture2D).resource_path
		if rp.begins_with("res://") and ResourceLoader.exists(rp):
			ikon_path = rp
	if ikon_path == "":
		# Simpan sumber ikon: nama fail PNG/tekstur dalam scene item.
		return {
			"id": str(barang.get("id_barang")),
			"nama": str(barang.get("nama_barang")),
			"ikon_path": "",
			"scene_path": laluan_scene,
		}
	return {
		"id": str(barang.get("id_barang")),
		"nama": str(barang.get("nama_barang")),
		"ikon_path": ikon_path,
		"scene_path": laluan_scene,
	}

## Cari nod trigger lapisan kawasan dalam dunia server ikut kumpulan.
func _cari_trigger_lapisan(kumpulan: String) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia) or not _dunia.is_inside_tree():
		return null
	for nod in _dunia.get_tree().get_nodes_in_group(kumpulan):
		if nod is Node2D and is_instance_valid(nod) and not nod.is_queued_for_deletion():
			if _dunia == nod or _dunia.is_ancestor_of(nod):
				return nod as Node2D
	return null

## Mesej klien tukar lapisan kawasan (tangga bumbung turun/naik sahaja).
## Server semak klien betul-betul di trigger sebelum benarkan, kemudian tukar
## ID lapisan, posisi (tangga), siar kesan dan kemas kini snapshot. Pintu
## bawah TheAquaHusk ditutup: semua aksi pintu bawah ditolak.
func _lapisan_kawasan_mesej(id: int, data: Dictionary) -> void:
	if not _klien.has(id):
		return
	var klien: Dictionary = _klien[id]
	if not bool(klien.get("siap", false)) or not bool(klien.get("pos_dihantar", false)):
		return
	if bool(klien.get("dalam_kapal", false)):
		return
	var aksi := str(data.get("aksi", ""))
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	var id_semasa: int = int(klien.get("id_lapisan_kawasan", 0))
	var id_baru: int = id_semasa
	var pos_baru: Vector2 = pos
	match aksi:
		"turun":
			if id_semasa != 0:
				return
			var tangga := _cari_trigger_lapisan("TanggaTurunAqua")
			if tangga == null or not tangga.has_method("dalam_jidar") or not bool(tangga.call("dalam_jidar", pos)):
				return
			var titik = tangga.get_node_or_null(str(tangga.get("titik_sasaran")))
			if titik is Node2D:
				pos_baru = (titik as Node2D).global_position
			id_baru = 1
		"naik":
			if id_semasa != 1:
				return
			var tangga_n := _cari_trigger_lapisan("TanggaNaikAqua")
			if tangga_n == null or not tangga_n.has_method("dalam_jidar") or not bool(tangga_n.call("dalam_jidar", pos)):
				return
			var titik_n = tangga_n.get_node_or_null(str(tangga_n.get("titik_sasaran")))
			if titik_n is Node2D:
				pos_baru = (titik_n as Node2D).global_position
			id_baru = 0
		_:
			return
	var sudut_hadap: float = 0.0 if aksi == "turun" else PI
	klien["id_lapisan_kawasan"] = id_baru
	klien["pos"] = pos_baru
	klien["pos_dihantar"] = true
	klien["rot"] = 0.0
	klien["rot_visual"] = sudut_hadap
	klien["bergerak"] = false
	klien["lapisan_kunci_pos_hingga"] = Time.get_ticks_msec() + 800
	klien["paksa_snap_hingga"] = Time.get_ticks_msec() + 500
	_siar_kesan({
		"type": "kesan", "kesan": "lapisan_kawasan",
		"id": str(id), "aksi": aksi, "id_lapisan": id_baru,
		"x": pos_baru.x, "y": pos_baru.y,
		"rot": 0.0, "rot_visual": sudut_hadap,
	})
	_hantar_world()

## Cari nod BrokenWallConsole dalam dunia server ikut id_konsol (0 = mana-mana).
func _cari_konsol_server(id_konsol: int) -> Node2D:
	if _dunia == null or not is_instance_valid(_dunia) or not _dunia.is_inside_tree():
		return null
	for nod in _dunia.get_tree().get_nodes_in_group("BrokenWallConsole"):
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if nod != _dunia and not _dunia.is_ancestor_of(nod):
			continue
		if id_konsol <= 0 or int(nod.get("id_konsol")) == id_konsol:
			return nod as Node2D
	return null

## Klien minta satu ketukan BrokenWallConsole. Server semak tangan kosong,
## jarak, sela ketukan, baki 5 ketukan dan status pemain; setiap ketukan
## memberi tepat satu item guna logik DropComponent yang sama dengan SP.
func _lombong_konsol(id_klien: int, id_konsol: int) -> void:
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
	if bool(klien.get("dalam_kapal", false)):
		return
	if has_method("_kapal_klien_dalam_kapal") and bool(call("_kapal_klien_dalam_kapal", id_klien)):
		return
	var vital: Dictionary = _vital_email(email)
	if bool(vital.get("mati", false)):
		return
	var konsol := _cari_konsol_server(id_konsol)
	if konsol == null or not konsol.has_method("gulung_drop_server"):
		return
	# Konsol hanya boleh di-scrap pada lapisan floor yang sama (bukan dari
	# atas bumbung ID 0). Klien lama tanpa medan lapisan dikecualikan.
	if not LapisanRef.server_sama_lapisan(self, id_klien, konsol):
		return
	if SuluhanRef.server_konsol_disekat_gelap(self, id_klien, konsol.global_position):
		SuluhanRef.server_tolak(self, id_klien, "harvest")
		return
	if not _klien_ada_tangan_kosong(id_klien):
		var kini := Time.get_ticks_msec()
		if kini - int(klien.get("konsol_tangan_tolak_ms", -100000)) >= 700:
			klien["konsol_tangan_tolak_ms"] = kini
			SuluhanRef.server_tolak(self, id_klien, "tangan")
		return
	if konsol.get("baki_ketukan") != null and int(konsol.get("baki_ketukan")) <= 0:
		return
	var pos: Vector2 = klien.get("pos", Vector2.ZERO)
	if konsol.has_method("dalam_jidar_harvest") and not bool(konsol.call("dalam_jidar_harvest", pos)):
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var sela := 1.0
	if konsol.get("sela_harvest") != null:
		sela = maxf(float(konsol.get("sela_harvest")), 0.1)
	var id_kesan: int = int(konsol.get("id_konsol"))
	if int(klien.get("konsol_id", 0)) == id_kesan:
		if sekarang - float(klien.get("konsol_masa", 0.0)) < sela:
			return
	var drops = konsol.call("gulung_drop_server")
	if typeof(drops) != TYPE_ARRAY or (drops as Array).is_empty():
		return
	var drop_mentah = (drops as Array)[0]
	if typeof(drop_mentah) != TYPE_DICTIONARY or (drop_mentah as Dictionary).is_empty():
		return
	if konsol.has_method("ambil_ketukan") and not bool(konsol.call("ambil_ketukan")):
		return
	var data_drop: Dictionary = drop_mentah
	if str(data_drop.get("id", "")) == "" or str(data_drop.get("id", "")) == "<null>":
		return
	klien["konsol_id"] = id_kesan
	klien["konsol_masa"] = sekarang
	var pos_k: Vector2 = konsol.global_position
	var baki := int(konsol.get("baki_ketukan")) if konsol.get("baki_ketukan") != null else -1
	_inventori_tambah(email, data_drop, 1)
	_hantar(id_klien, {
		"type": "drop", "item": data_drop, "jumlah": 1,
		"id": id_kesan, "x": pos_k.x, "y": pos_k.y,
		"dari_konsol": true,
	})
	_hantar_inventori(id_klien)
	_siar_kesan({
		"type": "kesan", "kesan": "konsol_harvest",
		"id": id_kesan, "x": pos_k.x, "y": pos_k.y,
		"oleh": id_klien, "sela_harvest": sela, "baki": baki,
	})
