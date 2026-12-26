extends Node2D

## Ujian migrasi isi statik biome lebah ke BiomeLebah.tscn:
## - Susunan statik (sarang, batu lombong, bunga, kristal, sumber) sama dengan
##   susunan yang dijana seed 20261208 sebelum migrasi.
## - Isi statik dibaca dari scene sahaja (tiada salinan berganda).
## - Gerak akar biome ikut gerakkan semua anak.
## - Benda dinamik (lebah, kritter, debu) tiada dalam tscn dan masih berjalan.
## - Klien MP tiada lebah tempatan dan tiada pendua, server tiada pendua.
## - Simpan/muat lebah (data_simpan_server / pakai_data_simpan_server) sama.

const BIOME := preload("res://scene/biome_lebah/BiomeLebah.tscn")
const LEVEL_SCENE := preload("res://scene/level_3/level_3.tscn")

const POSISI_DIJANGKA := {
	"SarangLebah": Vector2(0.0, -320.0),
	"SarangLebahNila": Vector2(-440.0, 240.0),
	"SarangLebahMagma": Vector2(440.0, 240.0),
	"BatuLombongAmber": Vector2(42.8137, -522.9075),
	"BatuLombongNila": Vector2(-299.0297, 333.683),
	"BatuLombongMagma": Vector2(600.5234, 285.5533),
	"BungaNektar1": Vector2(-36.0695, -431.299),
	"BungaNektar2": Vector2(-406.8331, 79.9841),
	"BungaNektar3": Vector2(-121.1169, -302.2126),
	"BungaNektar4": Vector2(-174.9717, -190.2816),
	"BungaNektar5": Vector2(-105.1859, 190.1676),
	"BungaNektar6": Vector2(223.1293, 88.4103),
	"BungaNektar7": Vector2(-94.9542, 496.5605),
	"BungaNektar8": Vector2(348.0862, 33.6127),
	"BungaNektar9": Vector2(-260.1743, 196.4215),
	"BungaNektar10": Vector2(105.9587, -304.6636),
	"BungaNektar11": Vector2(-495.8019, 18.1445),
	"BungaNektar12": Vector2(277.0117, -293.6445),
	"BungaNektar13": Vector2(469.9048, 125.0968),
	"BungaNektar14": Vector2(185.6733, -178.4558),
	"BungaNektar15": Vector2(-222.7622, -331.301),
	"BungaNektar16": Vector2(-285.8108, -39.985),
	"KristalMadu1": Vector2(139.4294, -645.3254),
	"KristalMadu2": Vector2(175.8882, -528.635),
	"KristalMadu3": Vector2(562.0579, 170.0708),
	"KristalMadu4": Vector2(-439.5405, -435.2937),
	"KristalMadu5": Vector2(-562.6654, 202.7598),
	"KristalMadu6": Vector2(-319.3539, 71.6719),
	"KristalMadu7": Vector2(-398.9733, 428.3699),
	"KristalMadu8": Vector2(-56.8816, -104.8251),
	"KristalMadu9": Vector2(569.9734, -30.8562),
	"KristalMadu10": Vector2(-410.1733, -27.9874),
	"KristalMadu11": Vector2(153.5643, 384.7554),
	"KristalMadu12": Vector2(387.8196, -55.8329),
	"BijihAsteroid1": Vector2(-7.1526, 316.3554),
	"BijihAsteroid2": Vector2(109.5566, -427.9808),
	"BijihAsteroid3": Vector2(-324.5596, -207.6768),
	"SerpihanKapal1": Vector2(134.4487, -444.0878),
	"SerpihanKapal2": Vector2(128.5864, 227.1431),
	"KristalTenaga1": Vector2(132.858, -149.468),
	"KristalTenaga2": Vector2(-400.0027, -148.2369),
	"KristalTenaga3": Vector2(225.7617, 458.194),
}

var lulus: bool = true


func _ready() -> void:
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame


func _kira_anak_awalan(ibu: Node, awalan: String) -> int:
	var bil: int = 0
	for c in ibu.get_children():
		if str(c.name).begins_with(awalan):
			bil += 1
	return bil


func _kira_lebah(ibu: Node) -> int:
	var bil: int = 0
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and ibu.is_ancestor_of(n):
			bil += 1
	return bil


func _semak_tscn_statistik() -> void:
	var state: SceneState = BIOME.get_state()
	var nama_semua: Array = []
	for i in state.get_node_count():
		nama_semua.append(str(state.get_node_name(i)))
	var statik_ok: bool = true
	for nama in POSISI_DIJANGKA.keys():
		if not nama_semua.has(nama):
			statik_ok = false
	_semak(statik_ok, "BiomeLebah.tscn ada semua %d node statik yang dibakar dari seed" % POSISI_DIJANGKA.size())
	var dinamik_bersih: bool = true
	for n in nama_semua:
		for awalan in ["Lebah", "Ratu", "Kumbang", "Capung", "Ngengat", "Kritter", "DebuMadu"]:
			if n.begins_with(awalan):
				dinamik_bersih = false
	_semak(dinamik_bersih, "BiomeLebah.tscn tiada lebah, ratu, kritter atau debu dinamik")
	var bil_sarang_state: int = 0
	for n in nama_semua:
		if str(n).begins_with("SarangLebah"):
			bil_sarang_state += 1
	_semak(bil_sarang_state == 3, "BiomeLebah.tscn ada 3 sarang (tiada pendua)")
	var state_level := LEVEL_SCENE.get_state()
	var ada_level: bool = false
	for i in state_level.get_node_count():
		if str(state_level.get_node_name(i)) == "BiomeLebah":
			ada_level = true
	_semak(ada_level, "level_3.tscn masih instance BiomeLebah")


func _semak_statistik_runtime(biome: Node2D) -> void:
	var kira: Dictionary = {
		"SarangLebah": _kira_anak_awalan(biome, "SarangLebah"),
		"BatuLombong": _kira_anak_awalan(biome, "BatuLombong"),
		"BungaNektar": _kira_anak_awalan(biome, "BungaNektar"),
		"KristalMadu": _kira_anak_awalan(biome, "KristalMadu"),
		"BijihAsteroid": _kira_anak_awalan(biome, "BijihAsteroid"),
		"SerpihanKapal": _kira_anak_awalan(biome, "SerpihanKapal"),
		"KristalTenaga": _kira_anak_awalan(biome, "KristalTenaga"),
		"Kristter": _kira_anak_awalan(biome, "Kumbang") + _kira_anak_awalan(biome, "Capung")
			+ _kira_anak_awalan(biome, "Ngengat"),
		"DebuMadu": _kira_anak_awalan(biome, "DebuMadu"),
		"NebulaLebah": _kira_anak_awalan(biome, "NebulaLebah"),
	}
	var jangka: Dictionary = {
		"SarangLebah": 3, "BatuLombong": 3, "BungaNektar": 16, "KristalMadu": 12,
		"BijihAsteroid": 3, "SerpihanKapal": 2, "KristalTenaga": 3,
		"Kristter": 17, "DebuMadu": 1, "NebulaLebah": 1,
	}
	var semua_ok: bool = true
	for k in jangka.keys():
		if int(kira[k]) != int(jangka[k]):
			semua_ok = false
			print("  kiraan ", k, " = ", kira[k], " dijangka ", jangka[k])
	_semak(semua_ok, "runtime baca isi statik dari scene tanpa salinan berganda (3/3/16/12/3/2/3 + dinamik 17/1/1)")

	var pos_ok: bool = true
	for nama in POSISI_DIJANGKA.keys():
		var nod := biome.get_node_or_null(nama) as Node2D
		if nod == null or nod.position.distance_to(POSISI_DIJANGKA[nama]) > 0.01:
			pos_ok = false
			print("  posisi ", nama, " = ", nod.position if nod != null else Vector2.INF)
	_semak(pos_ok, "semua 42 posisi statik sama dengan susunan seed 20261208")

	var batu := biome.get_node_or_null("BatuLombongAmber") as Area2D
	_semak(batu != null and batu.get("tekstur") != null and is_equal_approx(float(batu.get("skala")), 0.12),
		"BatuLombongAmber guna tekstur bijih dan skala 0.12")
	var bijih := biome.get_node_or_null("BijihAsteroid1") as Area2D
	_semak(bijih != null and bijih.get("tekstur") != null
			and str((bijih.get("tekstur") as Texture2D).resource_path).ends_with("bijih_asteroid.png"),
		"BijihAsteroid1 guna tekstur bijih")
	var tenaga := biome.get_node_or_null("KristalTenaga1") as Area2D
	_semak(tenaga != null and int(tenaga.get("hp_maks")) == 5
			and str((tenaga.get("tekstur") as Texture2D).resource_path).ends_with("kristal_tenaga.png"),
		"KristalTenaga1 guna tekstur kristal tenaga dan hp_maks 5")
	var bunga_ada_group: bool = true
	for n in get_tree().get_nodes_in_group("BungaNektar"):
		if is_instance_valid(n) and biome.is_ancestor_of(n) and not n.is_in_group("BungaNektar"):
			bunga_ada_group = false
	_semak(bunga_ada_group, "bunga pasang group BungaNektar masa runtime")


func _semak_simpan_muat_lebah(biome: Node2D) -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0
	var data: Dictionary = biome.call("data_simpan_server")
	var koloni: Array = data.get("koloni", [])
	_semak(koloni.size() == 3, "data_simpan_server ada 3 koloni")
	var jumlah_slot: int = 0
	var ada_pekerja_amber: bool = false
	for e in koloni:
		var slot: Array = e.get("slot", [])
		for s in slot:
			jumlah_slot += 1
			if str(e.get("nama", "")) == "Amber" and str(s.get("jenis", "")) == "pekerja" and not ada_pekerja_amber:
				s["hidup"] = false
				s["baki"] = 0.35
				ada_pekerja_amber = true
		if str(e.get("nama", "")) == "Amber":
			e["madu"] = 7
	_semak(jumlah_slot == 26, "slot lebah disimpan 26 (%d)" % jumlah_slot)

	biome.call("pakai_data_simpan_server", data)
	await _tunggu(80)
	_semak(_kira_lebah(biome) == 25, "muat semula: 25 lebah hidup (1 mati menunggu respawn)")
	var sarang_amber := biome.get_node_or_null("SarangLebah")
	_semak(sarang_amber != null and int(sarang_amber.get("madu")) == 7,
		"muat semula: madu sarang Amber pulih (7)")
	_semak(_kira_anak_awalan(biome, "SarangLebah") == 3 and _kira_anak_awalan(biome, "BungaNektar") == 16,
		"muat semula tidak hasilkan sarang/bunga berganda")
	await _tunggu(800)
	_semak(_kira_lebah(biome) == 26, "lebah mati dalam simpanan hidup semula ikut baki masa (%d)" % _kira_lebah(biome))


func _jalan() -> void:
	if get_tree().current_scene == null:
		get_tree().current_scene = self
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0

	_semak_tscn_statistik()

	# 1) SP: isi statik dari scene, animasi bunga, gerak akar, simpan/muat.
	var biome: Node2D = BIOME.instantiate()
	biome.position = Vector2(500.0, 200.0)
	add_child(biome)
	await _tunggu(320)
	_semak_statistik_runtime(biome)
	_semak(_kira_lebah(biome) == 26, "SP: 26 lebah dilahirkan (%d)" % _kira_lebah(biome))

	var bunga_rot: Dictionary = {}
	for i in range(1, 17):
		var b := biome.get_node_or_null("BungaNektar%d" % i) as Node2D
		if b != null:
			bunga_rot[b] = b.rotation
	await _tunggu(650)
	var bunga_bergerak: int = 0
	for b in bunga_rot.keys():
		if is_instance_valid(b) and absf((b as Node2D).rotation - float(bunga_rot[b])) > 0.002:
			bunga_bergerak += 1
	_semak(bunga_bergerak >= 10, "animasi goyang bunga masih berjalan (%d/16)" % bunga_bergerak)

	# Gerak akar: semua anak ikut bergerak.
	var sarang0 := biome.get_node("SarangLebah") as Node2D
	var bunga0 := biome.get_node("BungaNektar1") as Node2D
	var dunia0 := sarang0.global_position
	biome.position += Vector2(-800.0, 600.0)
	await get_tree().physics_frame
	_semak(sarang0.global_position.distance_to(dunia0 + Vector2(-800.0, 600.0)) < 0.01
			and bunga0.global_position.distance_to(biome.position + POSISI_DIJANGKA["BungaNektar1"]) < 0.01,
		"gerak akar BiomeLebah ikut gerakkan sarang dan bunga")
	biome.position = Vector2(500.0, 200.0)
	await get_tree().physics_frame

	await _semak_simpan_muat_lebah(biome)
	biome.queue_free()
	await _tunggu(120)

	# 2) Klien MP: tiada lebah tempatan, tiada pendua statik.
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 4242
	var klien: Node2D = BIOME.instantiate()
	add_child(klien)
	await _tunggu(250)
	_semak(_kira_anak_awalan(klien, "SarangLebah") == 3 and _kira_anak_awalan(klien, "BungaNektar") == 16
			and _kira_anak_awalan(klien, "KristalMadu") == 12 and _kira_anak_awalan(klien, "BatuLombong") == 3,
		"MP klien: 3 sarang, 16 bunga, 12 kristal, 3 batu tanpa pendua")
	_semak(_kira_lebah(klien) == 0, "MP klien: tiada lebah AI tempatan (%d)" % _kira_lebah(klien))
	klien.queue_free()
	await _tunggu(80)

	# 3) Server MP: tiada pendua, 26 lebah masih lahir.
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	NetworkManager.seed_dunia = 4242
	var server: Node2D = BIOME.instantiate()
	add_child(server)
	await _tunggu(400)
	_semak(_kira_anak_awalan(server, "SarangLebah") == 3 and _kira_anak_awalan(server, "BungaNektar") == 16
			and _kira_anak_awalan(server, "Kritter") == 0,
		"MP server: isi statik tunggal sahaja (3 sarang, 16 bunga)")
	_semak(_kira_lebah(server) == 26, "MP server: 26 lebah dilahirkan (%d)" % _kira_lebah(server))
	server.queue_free()
	await _tunggu(80)
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0

	print("LULUS=%s" % str(lulus))
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
