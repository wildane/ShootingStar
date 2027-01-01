extends "res://server/server_resipi.gd"

const LapisanRef := preload("res://scene/Area/TheAquaHusk/LapisanKawasan.gd")

## Modul musuh server: senarai musuh, jenis mob, siaran kesan dan lombong.

## Bunyi kerja berjadual (contoh ketukan bina perabot) yang dihantar kemudian.
var _bunyi_tertunda: Array = []
## Drop terus mob (Semut) yang menunggu 0.5 s sama seperti singleplayer.
var _drop_musuh_tertunda: Array = []
## Lendir musuh (Husk, Raider, boss) yang aktif di server: id -> rekod.
var _lendir_server: Dictionary = {}
var _id_lendir_server := 1

## Nod mob hidup yang dimiliki server. Tapisan kumpulan penting kerana
## meteorit juga menyimpan meta "id_net" (ruang id berasingan); tanpa tapisan
## carian id boleh memulangkan meteorit, bukan musuh.
func _nod_musuh_hidup(nod) -> bool:
	if not is_instance_valid(nod) or nod.is_queued_for_deletion():
		return false
	if not (nod is Node2D):
		return false
	if not (nod.is_in_group("enemy") or nod.is_in_group("Lebah")):
		return false
	if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
		return false
	return true

## Kumpulan calon musuh dalam dunia semasa, guna kumpulan sedia ada dan bukan
## find_children("*") seluruh pokok. Susunan/penapis sama dengan imbasan lama.
func _nod_musuh_semua() -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia) or not is_inside_tree():
		return senarai
	var sudah: Dictionary = {}
	for nama in ["enemy", "Lebah"]:
		for nod in get_tree().get_nodes_in_group(nama):
			if not is_instance_valid(nod) or not (nod is Node2D):
				continue
			if nod == _dunia or not _dunia.is_ancestor_of(nod):
				continue
			var id: int = nod.get_instance_id()
			if sudah.has(id):
				continue
			sudah[id] = true
			senarai.append(nod)
	return senarai

func _cari_musuh_node(id_musuh: int) -> Node:
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return null
	for nod in _nod_musuh_semua():
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) == id_musuh:
			return nod
	return null

## Semua musuh hidup yang dimiliki server: husk, boss dan lebah biome.
## termasuk_lebah=false untuk snapshot penuh berkala: lebah sudah dihantar
## 30 Hz dalam snapshot "musuh_laju" (elak data berganda dan beban JSON).
func _senarai_musuh(termasuk_lebah: bool = true) -> Array:
	var senarai: Array = []
	if _dunia == null or not is_instance_valid(_dunia):
		return senarai
	for nod in _nod_musuh_semua():
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if not termasuk_lebah and nod.is_in_group("Lebah"):
			continue
		var jenis := _jenis_musuh(nod)
		# GalaxyFish, PutterFish dan Piranha yang sedang mati kekal dalam
		# snapshot sehingga animasi mati habis supaya semua klien main animasi
		# yang sama. Mob lain dibuang sebaik sedang mati.
		if (_benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying"))) and not _jenis_mati_sama(jenis):
			continue
		var hp_nilai = nod.get("hp")
		if hp_nilai == null:
			var hc: Node = nod.get_node_or_null("HealthComponent")
			if hc != null:
				hp_nilai = hc.get("hp")
		if hp_nilai == null:
			continue
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var n: Node2D = nod
		var vel := Vector2.ZERO
		if "velocity" in nod:
			var v = nod.get("velocity")
			if v is Vector2:
				vel = v
		var data_musuh := {
			"id": int(nod.get_meta("id_net")),
			"jenis": jenis,
			"x": n.global_position.x,
			"y": n.global_position.y,
			"rot": n.global_rotation,
			"vx": vel.x,
			"vy": vel.y,
			"hp": int(hp_nilai),
			# ID lapisan kawasan (0 luar, 1 dalam TheAquaHusk) supaya cermin mob
			# klien ikut lapisan sama untuk sasaran auto-aim/tembakan.
			"lapisan": LapisanRef.id_dari_nod(nod),
			# Keadaan ditentukan server: ikon tembak & senjata klien ikut nilai ini.
			"jenis_state": int(JenisMob.jenis_nod(nod)),
			"keadaan": int(JenisMob.keadaan_nod(nod)),
		}
		# Ikan yang sedang lari: klien guna untuk gerak licin antara snapshot.
		if jenis == "fish":
			data_musuh["lari"] = _benar(nod.get("is_panicking")) or _benar(nod.get("is_fleeing"))
		if "_marah" in nod and nod.get("_marah") != null:
			data_musuh["marah"] = float(nod.get("_marah"))
		if "_fasa_serang" in nod and nod.get("_fasa_serang") != null:
			data_musuh["fasa"] = str(nod.get("_fasa_serang"))
		if "_amaran" in nod and nod.get("_amaran") != null:
			data_musuh["amaran"] = float(nod.get("_amaran"))
		senarai.append(data_musuh)
	return senarai

## Jenis mob yang dihantar ke klien. Ikut scene sebenar mob (sama macam
## single player): fish (GalaxyFish), piranha, putter, husk, raider, boss,
## atau lebah:<laluan scene>. Klien memuat scene daripada nama jenis ini.
func _jenis_musuh(nod: Node) -> String:
	if nod.is_in_group("SemutAnt"):
		var laluan_semut: String = str(nod.scene_file_path)
		if laluan_semut != "":
			return "semut:" + laluan_semut
		return "semut"
	if nod.is_in_group("Lebah"):
		var laluan_lebah: String = str(nod.scene_file_path)
		if laluan_lebah != "":
			return "lebah:" + laluan_lebah
		return "lebah"
	var laluan: String = str(nod.scene_file_path)
	if laluan.contains("Piranha"):
		return "piranha"
	if laluan.contains("PutterFish"):
		return "putter"
	if laluan.contains("GalaxyFish"):
		return "fish"
	if laluan.contains("AquaHuskMiniBoss"):
		return "boss"
	var skrip = nod.get_script()
	if skrip != null and str(skrip.resource_path).contains("AquaHuskMiniBoss"):
		return "boss"
	if nod.is_in_group("Raider") or str(nod.get("mod_penyerang")) == "true" or laluan.contains("HuskLurkerRaider"):
		return "raider"
	return "husk"

## Ikan yang berkongsi logik dan animasi mati GalaxyFish.
func _jenis_mati_sama(jenis: String) -> bool:
	return jenis == "fish" or jenis == "piranha" or jenis == "putter"

func _hp_musuh(nod) -> int:
	var hp_nilai = nod.get("hp")
	if hp_nilai == null:
		var hc: Node = nod.get_node_or_null("HealthComponent")
		if hc != null:
			hp_nilai = hc.get("hp")
	if hp_nilai == null:
		return 1
	return int(hp_nilai)

func _hantar_musuh() -> void:
	# Sarang dan serangan balas tinggal di modul terbitan (server_lebah.gd);
	# panggil dinamik supaya modul asas ini kekal boleh dikompil sendiri.
	var senarai_sarang: Array = []
	if has_method("_senarai_sarang"):
		senarai_sarang = call("_senarai_sarang")
	var serangan: Dictionary = {}
	if has_method("_senarai_serangan"):
		serangan = call("_senarai_serangan")
	var data := {
		"type": "musuh",
		"musuh": _senarai_musuh(false),
		"sarang": senarai_sarang,
		"serangan": serangan,
	}
	_hantar_snapshot_semua(data)

## Snapshot laju (30 Hz) untuk lebah dan ikan yang sedang lari.
## Hanya kemas kini posisi/velocity; klien tidak buang musuh lain.
func _hantar_musuh_lari() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	var senarai: Array = []
	for nod in _nod_musuh_semua():
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		if _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")):
			continue
		var lebah: bool = nod.is_in_group("Lebah")
		var ikan_lari: bool = false
		if not lebah:
			if str(nod.scene_file_path).find("GalaxyFish") == -1:
				continue
			ikan_lari = _benar(nod.get("is_panicking")) or _benar(nod.get("is_fleeing"))
			if not ikan_lari:
				continue
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var n: Node2D = nod
		var vel := Vector2.ZERO
		if "velocity" in nod:
			var v = nod.get("velocity")
			if v is Vector2:
				vel = v
		var jenis := _jenis_musuh(nod)
		var data_laju := {
			"id": int(nod.get_meta("id_net")),
			"jenis": jenis,
			"x": n.global_position.x,
			"y": n.global_position.y,
			"rot": n.global_rotation,
			"vx": vel.x,
			"vy": vel.y,
			"hp": _hp_musuh(nod),
			"jenis_state": int(JenisMob.jenis_nod(nod)),
			"keadaan": int(JenisMob.keadaan_nod(nod)),
			"lari": ikan_lari,
		}
		# Lebah hanya dihantar dalam snapshot laju: sertakan kemarahan/fasa
		# supaya cermin klien boleh memicu muzik lawan dan visual sama macam SP.
		if "_marah" in nod and nod.get("_marah") != null:
			data_laju["marah"] = float(nod.get("_marah"))
		if "_fasa_serang" in nod and nod.get("_fasa_serang") != null:
			data_laju["fasa"] = str(nod.get("_fasa_serang"))
		if "_amaran" in nod and nod.get("_amaran") != null:
			data_laju["amaran"] = float(nod.get("_amaran"))
		senarai.append(data_laju)
	if senarai.is_empty():
		return
	_hantar_snapshot_semua({"type": "musuh_laju", "musuh": senarai})

## Siar satu mesej kesan kepada semua klien yang sudah siap.
func _siar_kesan(data: Dictionary) -> void:
	for id in _klien.keys():
		if _klien[id]["siap"]:
			_hantar(id, data)

## Siar bunyi (kesan "bunyi") kepada klien. Dipanggil oleh Sfx.mainkan* semasa
## mod server. kecuali_id mengecualikan klien yang sudah main bunyi tempatan.
func siar_bunyi(nama: String, posisi: Vector2, isipadu_db: float = -6.0,
		pic: float = 1.0, ada_posisi: bool = true, kecuali_id: int = -1) -> void:
	var data := {
		"type": "kesan", "kesan": "bunyi", "nama": nama,
		"x": posisi.x, "y": posisi.y, "vol": isipadu_db, "pic": pic,
		"pos": ada_posisi,
	}
	for id in _klien.keys():
		if int(id) == kecuali_id:
			continue
		if _klien[id]["siap"]:
			_hantar(int(id), data)

## Jalankan panggilan kod singleplayer dengan nama bunyi tertentu disenyapkan
## daripada siaran server (sudah dimainkan klien melalui kesan eksplisit).
func _dengan_bunyi_senyap(nama_senarai: Array, tindakan: Callable) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	var lama: Array = []
	if sfx != null:
		lama = sfx.get("jangan_siar_nama")
		sfx.set("jangan_siar_nama", nama_senarai)
	tindakan.call()
	if sfx != null:
		sfx.set("jangan_siar_nama", lama)

## Ketukan bunyi kerja bina perabot dijadualkan supaya pemain lain mendengar
## rentak yang sama seperti singleplayer (0.26 s setiap ketukan).
func _bina_mula(id: int, data: Dictionary) -> void:
	if not _klien.has(id) or not bool(_klien[id].get("siap", false)):
		return
	var pos := Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	if data.has("id") or data.has("jenis") or data.has("scene_path"):
		_skill_catat_klien(id, "build", 1)
	for i in 4:
		_bunyi_tertunda.append({
			"masa": 0.26 * float(i), "nama": "bina", "pos": pos,
			"vol": -7.0, "pic": 1.0, "kecuali": id,
		})

func _kemas_kini_bunyi_tertunda(delta: float) -> void:
	var i := _bunyi_tertunda.size() - 1
	while i >= 0:
		var e: Dictionary = _bunyi_tertunda[i]
		e["masa"] = float(e["masa"]) - delta
		if float(e["masa"]) <= 0.0:
			_bunyi_tertunda.remove_at(i)
			siar_bunyi(str(e["nama"]), e["pos"], float(e["vol"]), float(e["pic"]), true, int(e["kecuali"]))
		i -= 1

## Klien menembak musuh: server yang tentukan HP dan kematian.
## `dari_kapal` = ketukan gerudi Mining Ship yang dikira server sendiri. Pemandu
## berada dalam kapal dan tangan kosong, jadi semakan alat tangan tidak dipakai
## (sama seperti SP: kapal lombong melombong tanpa alat tangan pemain).
func _lombong_musuh(id_klien: int, id_musuh: int, damage: float = 1.0,
		dari_kapal: bool = false) -> void:
	if not _klien.has(id_klien):
		return
	if not dari_kapal and not _klien_ada_alat_untuk_aksi(id_klien, "lombong"):
		return
	if not dari_kapal:
		_dur_turun_alat_tangan(id_klien, "item_0045", 1)
	if _dunia == null or not is_instance_valid(_dunia) or id_musuh <= 0:
		return
	# Had klien kekal 20. Ketukan gerudi Mining Ship dikira server dan formula
	# SP boleh sampai 23 (Power Drill Lv10), jadi jangan potong lebih awal.
	damage = clampf(damage, 0.0, 23.0 if dari_kapal else 20.0)
	if damage <= 0.0:
		damage = 1.0
	if not dari_kapal and _klien.has(id_klien):
		var tw_ax = _klien[id_klien].get("tool_weapon", {})
		if typeof(tw_ax) == TYPE_DICTIONARY and (str((tw_ax as Dictionary).get("right_hand", "")) == "item_0045" or str((tw_ax as Dictionary).get("left_hand", "")) == "item_0045"):
			damage = clampf(damage * _skill_darab_email(_email_klien(id_klien), "axe_damage"), 0.0, 20.0)
	for nod in _nod_musuh_semua():
		if not _nod_musuh_hidup(nod):
			continue
		if int(nod.get_meta("id_net", 0)) != id_musuh:
			continue
		if not dari_kapal and not LapisanRef.server_sama_lapisan(self, id_klien, nod):
			return
		if not dari_kapal and SuluhanRef.server_tolak_aksi_gelap(self, id_klien, "lombong", (nod as Node2D).global_position, nod as Node):
			return
		var bunyi_senyap: Array = []
		if _jenis_mati_sama(_jenis_musuh(nod)):
			bunyi_senyap = ["letupan"]
		_dengan_bunyi_senyap(bunyi_senyap, func():
			if nod.has_method("take_damage"):
				nod.call("take_damage", damage)
			elif nod.get_node_or_null("HealthComponent") != null:
				nod.get_node("HealthComponent").call("take_damage", damage)
		)
		if not dari_kapal:
			_skill_catat_klien(id_klien, "axe_hit", 1)
		if is_instance_valid(nod):
			var mati_skill: bool = _benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying")) or not _nod_musuh_hidup(nod)
			if mati_skill and not nod.has_meta("skill_bunuh"):
				nod.set_meta("skill_bunuh", true)
				_skill_catat_klien(id_klien, "mob_kill", 1)
			_catat_drop_musuh(id_klien, nod)
		# Siar kesan lombong kepada klien lain supaya bunyi ketukan didengar.
		var kesan := {"type": "kesan", "kesan": "lombong", "musuh": id_musuh}
		for id_lain in _klien.keys():
			if id_lain == id_klien:
				continue
			if _klien[id_lain]["siap"]:
				_hantar(id_lain, kesan)
		return

## Semua mob kini meninggalkan mayat untuk di-harvest melalui MayatMob,
## termasuk Semut, Piranha, PutterFish, Husk/Raider/Boss/Lebah dan GalaxyFish.
## Tiada drop terus berasingan supaya loot tidak berganda.
func _musuh_drop_terus(_musuh: Node) -> bool:
	return false

## Catat drop terus apabila mob mula mati kerana tembakan klien. Drop diberi
## selepas 0.5 s (masa yang sama dengan singleplayer). Server tidak jalankan
## DropComponent.trigger_drop() supaya inventori server tidak dikacau; item
## dipilih dengan jadual peratus yang sama dan masuk beg pembunuh.
func _catat_drop_musuh(id_klien: int, musuh: Node) -> void:
	if not is_instance_valid(musuh) or not _musuh_drop_terus(musuh):
		return
	if not (_benar(musuh.get("sedang_mati")) or _benar(musuh.get("is_dying"))):
		return
	if musuh.has_meta("drop_terus_dijadual"):
		return
	musuh.set_meta("drop_terus_dijadual", true)
	var email := _email_klien(id_klien)
	if email == "":
		return
	var drop: Dictionary = call("_pilih_drop_server", musuh)
	if drop.is_empty():
		return
	var pos: Vector2 = (musuh as Node2D).global_position
	# Semut: kuantiti rawak 1-2 (sama seperti singleplayer).
	var jumlah := 1
	if musuh.is_in_group("SemutAnt"):
		jumlah = randi_range(1, 2)
	_drop_musuh_tertunda.append({
		"masa": 0.5, "klien": id_klien, "email": email,
		"drop": drop, "pos": pos, "jumlah": jumlah,
		"id": int(musuh.get_meta("id_net", 0)),
	})

## Beri drop terus yang sudah tamat 0.5 s kepada pemilik yang membunuh mob.
func _kemas_kini_drop_musuh(delta: float) -> void:
	var i := _drop_musuh_tertunda.size() - 1
	while i >= 0:
		var e: Dictionary = _drop_musuh_tertunda[i]
		e["masa"] = float(e["masa"]) - delta
		if float(e["masa"]) > 0.0:
			i -= 1
			continue
		_drop_musuh_tertunda.remove_at(i)
		var email := str(e.get("email", ""))
		var drop = e.get("drop", {})
		if email == "" or typeof(drop) != TYPE_DICTIONARY:
			i -= 1
			continue
		var jumlah := maxi(1, int(e.get("jumlah", 1)))
		_inventori_tambah(email, drop, jumlah)
		var id_klien := int(e.get("klien", 0))
		if _klien.has(id_klien) and bool(_klien[id_klien].get("siap", false)):
			_hantar_inventori(id_klien)
			var pos: Vector2 = e.get("pos", Vector2.ZERO)
			_hantar(id_klien, {
				"type": "drop", "item": drop, "jumlah": jumlah,
				"id": int(e.get("id", 0)), "x": pos.x, "y": pos.y,
				"dari_mob": true,
			})
		i -= 1

func _jenis_lendir_server(nod: Node) -> String:
	var skrip = nod.get_script()
	if skrip != null and str(skrip.resource_path).ends_with("lendir_boss.gd"):
		return "boss"
	var adegan := str(nod.scene_file_path)
	if adegan.contains("LendirRaider"):
		return "raider"
	return "husk"

## Hantar lendir musuh kepada semua klien berdekatan, sama seperti singleplayer:
## spawn (posisi/arah/kelajuan/jarak) dan pecah (posisi akhir). Nod lendir
## sebenar singleplayer dijalankan di server; klien hanya main visual yang sama.
func _kemas_kini_lendir() -> void:
	var wujud := {}
	for nod in get_tree().get_nodes_in_group("LendirServer"):
		if not is_instance_valid(nod) or nod.is_queued_for_deletion() or not (nod is Node2D):
			continue
		var n2: Node2D = nod
		var id := int(nod.get_meta("id_lendir_net", 0))
		if id <= 0:
			id = _id_lendir_server
			_id_lendir_server += 1
			nod.set_meta("id_lendir_net", id)
			var jenis := _jenis_lendir_server(nod)
			var arah_mentah = nod.get("arah")
			var arah: Vector2 = arah_mentah if arah_mentah is Vector2 else Vector2.RIGHT
			if arah.length() > 0.001:
				arah = arah.normalized()
			_lendir_server[id] = {"jenis": jenis, "pecah": false}
			_siar_kesan({
				"type": "kesan", "kesan": "lendir_muncul",
				"id": id, "jenis": jenis,
				"x": n2.global_position.x, "y": n2.global_position.y,
				"rot": n2.global_rotation,
				"dx": arah.x, "dy": arah.y,
				"kelajuan": float(nod.get("kelajuan")),
				"jarak_maksimum": float(nod.get("jarak_maksimum")),
				"hayat": float(nod.get("hayat")),
				"umur": float(nod.get("masa_hidup")),
				"jarak": float(nod.get("jarak_dilalui")),
			})
		wujud[str(id)] = true
		var rek = _lendir_server.get(id)
		if rek != null and not bool(rek.get("pecah", false)) and bool(nod.get("sudah_pecah")):
			rek["pecah"] = true
			var arah2_mentah = nod.get("arah")
			var arah2: Vector2 = arah2_mentah if arah2_mentah is Vector2 else Vector2.ZERO
			_siar_kesan({
				"type": "kesan", "kesan": "lendir_pecah",
				"id": id, "jenis": str(rek.get("jenis", "husk")),
				"x": n2.global_position.x, "y": n2.global_position.y,
				"dx": arah2.x, "dy": arah2.y,
			})
	for id in _lendir_server.keys():
		if not wujud.has(str(id)):
			_lendir_server.erase(id)

## Mob bukan ikan yang mula mati: siar kesan "musuh_mati" sekali supaya
## klien lain memainkan animasi mati dan bunyi yang sama. Ikan Galaxy guna
## kesan "ikan_mati_mula" yang berasingan.
func _kemas_kini_musuh_mati() -> void:
	if _dunia == null or not is_instance_valid(_dunia):
		return
	for nod in _nod_musuh_semua():
		if not (nod is Node2D) or not is_instance_valid(nod) or nod.is_queued_for_deletion():
			continue
		var jenis := _jenis_musuh(nod)
		if _jenis_mati_sama(jenis):
			continue
		if not (_benar(nod.get("sedang_mati")) or _benar(nod.get("is_dying"))):
			continue
		if nod.has_meta("mati_event_dihantar"):
			continue
		nod.set_meta("mati_event_dihantar", true)
		if not nod.has_meta("id_net"):
			nod.set_meta("id_net", _id_musuh)
			_id_musuh += 1
		var pos: Vector2 = (nod as Node2D).global_position
		var rot: float = (nod as Node2D).global_rotation
		_siar_kesan({
			"type": "kesan", "kesan": "musuh_mati",
			"id": int(nod.get_meta("id_net")), "jenis": jenis,
			"x": pos.x, "y": pos.y, "rot": rot,
		})
