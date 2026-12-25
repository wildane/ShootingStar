extends Node2D

## Ujian Part 10 (tanpa server):
## 10.1 Kesan perisai/caj/luka pemain jauh melalui MultiplayerWorld.
## 10.2 Kesan kapal: menara/kila tembakan, ekzos semua jenis kapal, kapal rosak,
##      scrap, teleport, serta bunyi railgun/letupan di server_kapal.

const KAPAL_KECIL := preload("res://scene/level_3/build_system/Spaceship/SpaceshipActual.tscn")
const KAPAL_LOMBONG := preload("res://scene/level_3/build_system/Spaceship/MiningShipActual.tscn")

var lulus: bool = true


class ServerUji:
	extends "res://server/server_dunia.gd"
	var kesan_disiar: Array = []
	var bunyi_disiar: Array = []
	var hantar_disiar: Array = []

	func _siar_kesan(data: Dictionary) -> void:
		kesan_disiar.append(data.duplicate(true))

	func siar_bunyi(nama: String, posisi: Vector2, isipadu_db: float = -6.0,
			pic: float = 1.0, ada_posisi: bool = true, kecuali_id: int = -1) -> void:
		bunyi_disiar.append({
			"nama": nama, "x": posisi.x, "y": posisi.y,
			"vol": isipadu_db, "pic": pic, "pos": ada_posisi, "kecuali": kecuali_id,
		})

	func _hantar(id: int, data: Dictionary) -> void:
		hantar_disiar.append([id, data.duplicate(true)])

	func _simpan_kapal() -> void:
		pass

	func _hantar_kapal() -> void:
		pass

	func _hantar_world() -> void:
		pass


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().physics_frame


func _buat_dunia_uji() -> Node:
	var ibu := Node2D.new()
	ibu.name = "IbuUji"
	add_child(ibu)
	var ysort := Node2D.new()
	ysort.name = "Y_Sort_Container"
	ibu.add_child(ysort)
	var mw := Node.new()
	mw.name = "MultiplayerWorld"
	mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
	ibu.add_child(mw)
	return mw


func _buat_pemain_konteks(pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "PemainUji"
	p.add_to_group("Player")
	p.set_meta("local", true)
	p.collision_layer = 1
	p.collision_mask = 0
	var c := CollisionShape2D.new()
	var kapsul := CapsuleShape2D.new()
	kapsul.radius = 6.0
	kapsul.height = 18.0
	c.shape = kapsul
	p.add_child(c)
	add_child(p)
	p.global_position = pos
	return p


func _kapal_data(id: int, jenis: String, pos: Vector2, tambahan: Dictionary = {}) -> Dictionary:
	var d := {
		"id": id, "jenis": jenis, "pemilik": "pemilik@test",
		"x": pos.x, "y": pos.y, "rot": 0.0, "vx": 0.0, "vy": 0.0, "rv": 0.0,
		"hp": 50.0, "hp_maks": 50.0, "tenaga": 100.0, "tenaga_maks": 100.0,
		"rosak": false, "railgun_aktif": true, "alat_aktif": false,
		"alat_hidup": false, "alat_menyentuh": false, "warna": "", "warna_alur": "",
		"penunggang": "2", "menara": [0.0, 0.0], "simpanan": [], "upgrade": {},
	}
	for k in tambahan.keys():
		d[k] = tambahan[k]
	return d


func _jalan() -> void:
	# ---- 10.1 Pemain jauh: perisai, caj, luka ----
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.user_id = "1"
	var pemain := _buat_pemain_konteks(Vector2(100.0, 100.0))
	var mw := _buat_dunia_uji()
	await _tunggu(2)

	var data_pemain := {
		"7": {
			"x": 130.0, "y": 120.0, "state": "base", "rot": 0.0, "rot_visual": 0.0,
			"nama": "Rakan", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}, "perisai": 2, "cas": true,
		},
	}
	mw.call("_on_world_update", data_pemain)
	await _tunggu(2)
	var nod: Node2D = mw.get("_pemain_jauh").get("7")
	_semak(nod != null and is_instance_valid(nod), "p10.1: pemain jauh di-spawn daripada snapshot")
	var hc = nod.get_node_or_null("HealthComponent") if nod != null else null
	_semak(hc != null and bool(hc.get("guna_perisai_mp")) and bool(hc.perisai_sedia()),
		"p10.1: perisai pemain jauh guna stok snapshot server")
	var glow = hc.get("_kesan_perisai") if hc != null else null
	_semak(glow != null and is_instance_valid(glow) and bool(glow.get("aktif")) and glow.visible,
		"p10.1: glow ShieldVisual pemain jauh menyala bila perisai > 0")
	var cas = nod.get_node_or_null("KesanCas") if nod != null else null
	_semak(cas != null and bool(cas.get("aktif")), "p10.1: KesanCas dipasang dan aktif untuk pemain jauh")
	_semak(str(hc.call("_find_player_sprite").name) == "SpriteBase" if hc != null else false,
		"p10.1: sprite kilat luka pilih sprite yang kelihatan (BaseState)")

	# Perisai habis + caj tamat -> glow dan ikon caj padam.
	var data_pemain2 := data_pemain.duplicate(true)
	data_pemain2["7"]["perisai"] = 0
	data_pemain2["7"]["cas"] = false
	mw.call("_on_world_update", data_pemain2)
	await _tunggu(2)
	_semak(hc != null and not bool(hc.perisai_sedia()),
		"p10.1: perisai 0 dalam snapshot -> perisai_sedia palsu")
	_semak(glow != null and is_instance_valid(glow) and not glow.visible,
		"p10.1: glow perisai padam bila stok habis")
	_semak(cas != null and not bool(cas.get("aktif")) and not cas.visible,
		"p10.1: ikon caj padam bila cas false")

	# Kesan serangan ke atas pemain jauh: perisai menyala, kemudian kilat luka.
	var data_pemain3 := data_pemain.duplicate(true)
	mw.call("_on_world_update", data_pemain3)
	await _tunggu(2)
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "kerosakan", "id": "7",
		"perisai": true, "baki_perisai": 1,
	})
	await _tunggu(1)
	_semak(glow != null and is_instance_valid(glow) and float(glow.get("_kilat")) > 0.0,
		"p10.1: kesan perisai semua klien kilatkan glow pemain jauh")
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "kerosakan", "id": "7",
		"perisai": false, "jumlah": 2.0, "pulih": "", "mati": false,
	})
	await _tunggu(1)
	var tween_luka = hc.get("active_hit_tween") if hc != null else null
	_semak(tween_luka != null and (tween_luka as Tween).is_valid(),
		"p10.1: kesan kerosakan pemain jauh main kilat luka + DamageNumber")

	# Event luka tiba sebelum pemain jauh wujud -> dipending dan dipakai bila spawn.
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "kerosakan", "id": "88",
		"perisai": false, "jumlah": 1.0, "pulih": "", "mati": false,
	})
	var data_lewat := {
		"88": {
			"x": 140.0, "y": 120.0, "state": "base", "rot": 0.0, "rot_visual": 0.0,
			"nama": "Lewat", "dalam_kapal": false, "bergerak": false,
			"lombong": {"hidup": false}, "perisai": 0, "cas": false,
		},
	}
	mw.call("_on_world_update", data_lewat)
	await _tunggu(2)
	var nod_lewat: Node2D = mw.get("_pemain_jauh").get("88")
	var hc_lewat = nod_lewat.get_node_or_null("HealthComponent") if nod_lewat != null else null
	_semak(hc_lewat != null and hc_lewat.get("active_hit_tween") != null,
		"p10.1: kesan kerosakan tertunda dipakai selepas pemain jauh spawn")

	# ---- 10.2 Kapal kecil: menara, ekzos, tembakan, rosak, scrap, teleport ----
	pemain.global_position = Vector2(300.0, 300.0)
	var data_kapal := _kapal_data(90, "kapal_kecil", Vector2(320.0, 300.0), {
		"vx": 100.0, "menara": [0.45, -0.35],
	})
	mw.call("_on_kapal_update", {"kapal": [data_kapal]})
	await _tunggu(2)
	var kapal: Node2D = mw.get("_kapal_server").get("90")
	_semak(kapal != null and is_instance_valid(kapal), "p10.2: kapal kecil snapshot di-spawn")
	var menara: Array = kapal.get("_menara")
	_semak(menara.size() == 2 and absf((menara[0] as Node2D).rotation - 0.45) <= 0.01,
		"p10.2: sudut menara rail gun ikut snapshot server")
	var ekzos = kapal.get("_ekzos")
	for _i in 40:
		kapal.call("_kemas_kini_ekzos_server", 1.0 / 60.0, Vector2(float(kapal.get("kelajuan")), 0.0))
	_semak(float(ekzos.get("intensiti")) > 0.5,
		"p10.2: api ekzos kapal lain menyala ikut kelajuan snapshot (%.2f)" % float(ekzos.get("intensiti")))

	# Tembakan rail gun daripada server: peluru visual + kilat muncung menara.
	var m0: Node2D = menara[0]
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "ship_shot", "pid": 501, "owner": "2",
		"musuh": 1, "index": 0,
		"dx": m0.global_position.x, "dy": m0.global_position.y, "mx": 400.0, "my": 300.0,
	})
	_semak((mw.get("_peluru_ship") as Dictionary).has(501),
		"p10.2: ship_shot spawn peluru visual yang sama untuk semua klien")
	var ada_kilat := m0.get_node_or_null("KilatMuncung") != null \
		or (menara[1] as Node2D).get_node_or_null("KilatMuncung") != null
	_semak(ada_kilat, "p10.2: menara rail gun berkilat pada muncung yang menembak")
	mw.call("_on_kesan_update", {"type": "kesan", "kesan": "ship_luput", "pid": 501})
	_semak(not (mw.get("_peluru_ship") as Dictionary).has(501),
		"p10.2: ship_luput buang peluru visual")

	# Kapal kena serang: kilat merah + nombor damage.
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "kapal_kerosakan", "kapal": 90,
		"damage": 5.0, "x": 320.0, "y": 300.0,
	})
	var badan: Node2D = kapal.get("_badan")
	_semak(badan.modulate.r > 1.0 or badan.modulate.g < 0.9,
		"p10.2: kapal kena serang berkilat merah melalui kesan SP yang sama")

	# Kapal rosak: api ekzos padam serta-merta dan tekstur rosak.
	var data_rosak := data_kapal.duplicate(true)
	data_rosak["rosak"] = true
	data_rosak["hp"] = 0.0
	data_rosak["vx"] = 0.0
	data_rosak["vy"] = 0.0
	kapal.call("pakai_state_kapal_server", data_rosak)
	_semak(bool(kapal.get("_rosak")) and float(ekzos.get("intensiti")) <= 0.01,
		"p10.2: kapal rosak padam api ekzos serta-merta")

	# Scrap: animasi bar yang sama mula di klien pemerhati.
	mw.call("_on_kesan_update", {"type": "kesan", "kesan": "kapal_scrap", "kapal": 90,
		"jenis": "kapal_kecil", "x": 320.0, "y": 300.0})
	_semak(bool(kapal.get("_sedang_scrap")) and kapal.get_node_or_null("AnimasiScrap") != null,
		"p10.2: AnimasiScrap bermula untuk kapal yang discrap")

	# Teleport naik/keluar kapal pemain jauh.
	var ysort := get_node("IbuUji/Y_Sort_Container")
	var sebelum := ysort.get_child_count()
	mw.call("_on_kesan_update", {
		"type": "kesan", "kesan": "kapal_keluar", "id": "7",
		"x": 320.0, "y": 300.0, "nx": 320.0, "ny": 326.0,
	})
	var ada_gate := false
	for anak in ysort.get_children():
		if anak is Node2D and anak.get_script() != null \
				and str(anak.get_script().resource_path).ends_with("KesanTeleport.gd"):
			ada_gate = true
	_semak(ada_gate and ysort.get_child_count() >= sebelum + 2,
		"p10.2: KesanTeleport dipaparkan di kedua-dua hujung untuk pemain lain")

	# ---- 10.2 Kapal lombong: ekzos gerudi + ekzos bergerak ----
	var data_lombong := _kapal_data(91, "kapal_lombong", Vector2(340.0, 300.0), {
		"alat_aktif": true, "alat_hidup": true, "alat_menyentuh": true,
		"warna": Color(1, 0.4, 0.4).to_html(), "warna_alur": Color(1, 0.5, 0.5).to_html(),
	})
	mw.call("_on_kapal_update", {"kapal": [data_kapal, data_lombong]})
	await _tunggu(1)
	var lombong: Node2D = mw.get("_kapal_server").get("91")
	_semak(lombong != null and is_instance_valid(lombong), "p10.2: kapal lombong snapshot di-spawn")
	var ekzos_l = lombong.get("_ekzos")
	for _i in 50:
		lombong.call("_kemas_kini_ekzos_server", 1.0 / 60.0, Vector2.ZERO)
	_semak(float(ekzos_l.get("intensiti")) >= 0.3,
		"p10.2: api ekzos Mining Ship menyala kecil semasa gerudi menyentuh objek (%.2f)"
		% float(ekzos_l.get("intensiti")))
	var data_lombong_rosak := data_lombong.duplicate(true)
	data_lombong_rosak["rosak"] = true
	data_lombong_rosak["hp"] = 0.0
	lombong.call("pakai_state_kapal_server", data_lombong_rosak)
	_semak(bool(lombong.get("_rosak")) and float(ekzos_l.get("intensiti")) <= 0.01,
		"p10.2: api ekzos Mining Ship padam bila kapal rosak")

	# ---- Server: bunyi railgun/alatan dan letupan kapal musnah ----
	NetworkManager.mod_server = true
	var srv := ServerUji.new()
	srv.name = "ServerUjiP10"
	add_child(srv)
	srv.add_to_group("ServerUtama")
	srv.set("_klien", {
		1: {"siap": true, "email": "p1@test", "kapal_id": 90, "dalam_kapal": true,
			"tool_weapon": {"right_hand": "item_0045"}},
		2: {"siap": true, "email": "p2@test", "kapal_id": 0, "dalam_kapal": false},
	})
	var kapal_k := {
		"id": 90, "jenis": "kapal_kecil", "pemilik": "p1@test",
		"x": 320.0, "y": 300.0, "rot": 0.0, "hp": 50.0, "hp_maks": 50.0,
		"tenaga": 100.0, "tenaga_maks": 100.0, "rosak": false,
		"railgun_aktif": true, "alat_aktif": false, "penunggang": 1,
		"simpanan": [], "upgrade": {}, "menara": [0.0, 0.0],
	}
	srv.set("_kapal", {90: kapal_k})
	srv.call("_kapal_railgun", 1, {"id": 90, "aktif": false})
	_semak((srv.bunyi_disiar as Array).size() == 1
		and str((srv.bunyi_disiar[0] as Dictionary).get("nama")) == "railgun_off"
		and not bool((srv.bunyi_disiar[0] as Dictionary).get("pos")),
		"p10.2: butang railgun mati siar bunyi railgun_off kepada semua klien")
	srv.call("_kapal_railgun", 1, {"id": 90, "aktif": true})
	_semak(str((srv.bunyi_disiar[-1] as Dictionary).get("nama")) == "railgun_on",
		"p10.2: butang railgun hidup siar bunyi railgun_on kepada semua klien")
	srv.bunyi_disiar.clear()
	kapal_k["jenis"] = "kapal_lombong"
	kapal_k["alat_aktif"] = false
	srv.call("_kapal_alat", 1, {"id": 90, "aktif": true})
	_semak((srv.bunyi_disiar as Array).size() == 1
		and str((srv.bunyi_disiar[0] as Dictionary).get("nama")) == "railgun_on",
		"p10.2: butang Mining Tool siar bunyi railgun_on/off yang sama")
	srv.kesan_disiar.clear()
	srv.bunyi_disiar.clear()
	kapal_k["penunggang"] = 1
	kapal_k["hp"] = 0.0
	srv.call("_kapal_rosakkan_oleh_mob", kapal_k)
	_semak(bool(kapal_k.get("rosak")) and bool(kapal_k.get("hp") == 0.0)
		and int(kapal_k.get("penunggang")) == 0,
		"p10.2: kapal musnah ditanda rosak dan penunggang diturunkan")
	var ada_bunyi_roboh := false
	for b in srv.bunyi_disiar:
		if str((b as Dictionary).get("nama", "")) == "roboh_siap":
			ada_bunyi_roboh = true
	_semak(ada_bunyi_roboh, "p10.2: bunyi roboh_siap (letupan kapal) disiarkan seperti singleplayer")
	var ada_keluar := false
	for k in srv.kesan_disiar:
		if str((k as Dictionary).get("kesan", "")) == "kapal_keluar" \
				and str((k as Dictionary).get("id", "")) == "1":
			ada_keluar = true
	_semak(ada_keluar, "p10.2: kesan kapal_keluar disiarkan untuk penunggang kapal musnah")

	NetworkManager.mod_server = false
	NetworkManager.aktif = false
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
