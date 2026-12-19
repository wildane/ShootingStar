extends Node2D

## Ujian headless Part 9: biome lebah server sahaja, state sarang/ratu/respawn
## dan cermin visual sengat ratu. Tidak menggunakan server rangkaian; guna
## mod_server / aktif NetworkManager secara langsung.

const BIOME := preload("res://scene/biome_lebah/BiomeLebah.tscn")
const SARANG := preload("res://scene/biome_lebah/SarangLebah.tscn")
const LEBAH := preload("res://scene/Mob/Lebah/LebahPekerja.tscn")
const SENGAT := preload("res://scene/Mob/Lebah/SengatRatu.tscn")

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


func _kira_lebah(ibu: Node) -> int:
	var bil := 0
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and ibu.is_ancestor_of(n):
			bil += 1
	return bil


func _kira_sarang(ibu: Node) -> int:
	var bil := 0
	for n in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(n) and ibu.is_ancestor_of(n):
			bil += 1
	return bil


func _bil_spesies(ibu: Node, spesies: String) -> int:
	var bil := 0
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and ibu.is_ancestor_of(n) \
				and str(n.get("spesies")) == spesies:
			bil += 1
	return bil


func _jalan() -> void:
	# 1) Klien multiplayer: biome bina pemandangan + sarang visual sahaja.
	NetworkManager.aktif = true
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 4242
	var biome_klien := BIOME.instantiate()
	add_child(biome_klien)
	await _tunggu(100)
	_semak(_kira_sarang(biome_klien) == 3, "klien: 3 sarang visual dibina")
	_semak(_kira_lebah(biome_klien) == 0, "klien: tiada lebah AI tempatan (0)")
	_semak(bool(biome_klien.call("_klien_mp")), "klien: biome dikesan sebagai mod klien (simulasi koloni dilangkau)")
	var semua_sarang_klien: bool = true
	for n in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(n) and biome_klien.is_ancestor_of(n):
			if n.is_processing() or n.collision_layer != 0:
				semua_sarang_klien = false
	_semak(semua_sarang_klien, "klien: sarang visual tiada proses/collision tempatan")
	# State server dipakai pada sarang cermin klien.
	var sarang_uji := SARANG.instantiate()
	add_child(sarang_uji)
	await _tunggu(30)
	sarang_uji.call("pakai_state_server", {
		"madu": 0, "marah": 5.0, "ratu_keluar": true, "habis": true,
		"pasif": true, "masa_semua": 123.0,
	})
	_semak(int(sarang_uji.get("madu")) == 0 and is_equal_approx(float(sarang_uji.get("marah")), 5.0)
		and bool(sarang_uji.get("ratu_keluar")) and bool(sarang_uji.get("habis"))
		and bool(sarang_uji.get("pasif")), "klien: state sarang server dipakai")
	_semak(is_equal_approx(float(sarang_uji.get("masa_respawn")), 123.0),
		"klien: baki masa respawn sarang dipakai (%.1f)" % float(sarang_uji.get("masa_respawn")))
	var label = sarang_uji.get_node_or_null("PemasaRespawn")
	_semak(label != null and (label as Label).visible and (label as Label).text == "02:03",
		"klien: label pemasa respawn dipapar (%s)" % (str((label as Label).text) if label != null else "tiada"))
	var sprite = sarang_uji.get_node_or_null("Sprite2D") as Sprite2D
	_semak(sprite != null and sprite.modulate != Color.WHITE, "klien: sarang habis jadi gelap")
	# Cermin lebah: state marah/fasa/amaran daripada server.
	var lebah_uji := LEBAH.instantiate()
	add_child(lebah_uji)
	await _tunggu(30)
	lebah_uji.set_physics_process(false)
	lebah_uji.set_process(false)
	lebah_uji.call("pakai_state_server", {"marah": 4.0, "fasa": "bersedia", "amaran": 1.0})
	var spr_l = lebah_uji.get_node_or_null("Sprite2D") as Sprite2D
	_semak(is_equal_approx(float(lebah_uji.get("_marah")), 4.0)
		and str(lebah_uji.get("_fasa_serang")) == "bersedia"
		and is_equal_approx(float(lebah_uji.get("_amaran")), 1.0),
		"klien: state lebah marah/fasa/amaran dipakai")
	_semak(spr_l != null and spr_l.modulate != Color.WHITE, "klien: amaran lebah diwarnakan")
	lebah_uji.call("pakai_state_server", {"marah": 0.0, "fasa": "", "amaran": 0.0})
	_semak(spr_l != null and spr_l.modulate == Color.WHITE, "klien: lebah tenang warna putih semula")
	# Cermin sengat ratu: gerak ikut arah/kelajuan sendiri, tiada group/collision.
	var sengat := SENGAT.instantiate() as Node2D
	sengat.set("visual_mp", true)
	sengat.set("kelajuan", 240.0)
	sengat.set("jarak_maksimum", 30.0)
	sengat.set("hayat", 5.0)
	sengat.set("arah", Vector2.RIGHT)
	add_child(sengat)
	sengat.global_position = Vector2.ZERO
	await _tunggu(60)
	_semak(not sengat.is_in_group("SengatRatu"), "klien: cermin sengat ratu tiada group server")
	_semak(sengat.collision_layer == 0 and sengat.collision_mask == 0,
		"klien: cermin sengat ratu tiada collision")
	_semak(sengat.global_position.x > 5.0, "klien: cermin sengat ratu bergerak ikut arah (%.1f)" % sengat.global_position.x)
	await _tunggu(120)
	_semak(not is_instance_valid(sengat), "klien: cermin sengat ratu hilang selepas jarak maksimum")
	biome_klien.queue_free()
	sarang_uji.queue_free()
	await _tunggu(60)

	# 2) Server: biome, sarang, lebah dan ratu disimulasikan di server sahaja.
	NetworkManager.aktif = false
	NetworkManager.mod_server = true
	NetworkManager.seed_dunia = 4242
	var biome := BIOME.instantiate()
	add_child(biome)
	await _tunggu(200)
	_semak(_kira_sarang(biome) == 3, "server: 3 sarang dibina")
	_semak(_kira_lebah(biome) == 26, "server: 26 lebah biome dilahirkan (%d)" % _kira_lebah(biome))
	_semak(biome.is_processing(), "server: simulasi koloni biome berjalan")
	var lebah_ada_sarang: bool = true
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n) and not is_instance_valid(n.get("sarang")):
			lebah_ada_sarang = false
	_semak(lebah_ada_sarang, "server: setiap lebah terikat pada sarang")
	# Sarang server: harvest ikut logik singleplayer -> madu turun, marah, ratu keluar.
	var sarang_server: Node2D = null
	for n in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n) and str(n.name).begins_with("SarangLebah"):
			sarang_server = n
			break
	if sarang_server == null:
		for n in get_tree().get_nodes_in_group("SarangLebah"):
			if is_instance_valid(n) and biome.is_ancestor_of(n):
				sarang_server = n
				break
	_semak(sarang_server != null, "server: sarang dijumpai")
	if sarang_server != null:
		var madu_awal := int(sarang_server.get("madu"))
		sarang_server.call("harvest")
		await _tunggu(30)
		_semak(int(sarang_server.get("madu")) == madu_awal - 1,
			"server: harvest kurangkan madu (%d -> %d)" % [madu_awal, int(sarang_server.get("madu"))])
		_semak(float(sarang_server.get("marah")) > 0.0, "server: koloni marah selepas harvest")
		_semak(bool(sarang_server.get("ratu_keluar")) and _bil_spesies(biome, "ratu") >= 1,
			"server: ratu keluar bila madu <= %d" % int(sarang_server.get("madu_ratu_keluar")))
		sarang_server.call("harvest")
		await _tunggu(20)
		sarang_server.call("harvest")
		await _tunggu(30)
		_semak(bool(sarang_server.get("habis")) and int(sarang_server.get("madu")) == 0,
			"server: sarang habis bila madu tamat")
	# Musnahkan semua lebah + ratu: setiap koloni jadi pasif dan timer respawn bermula.
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n):
			var hc = n.get_node_or_null("HealthComponent")
			if hc != null:
				hc.call("take_damage", 999.0)
	await _tunggu(80)
	var semua_pasif: bool = true
	var timer_sah: bool = true
	for n in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n):
			if not bool(n.get("pasif")):
				semua_pasif = false
			if not is_equal_approx(float(n.get("masa_respawn")), float(biome.get("masa_respawn_semua"))):
				# Mungkin sudah berdetik beberapa bingkai; pastikan positif dan dekat.
				if float(n.get("masa_respawn")) <= 0.0 or float(n.get("masa_respawn")) > float(biome.get("masa_respawn_semua")):
					timer_sah = false
	_semak(semua_pasif, "server: semua sarang pasif selepas semua lebah musnah")
	_semak(timer_sah, "server: timer respawn 5 minit bermula pada sarang")
	# Percepatkan respawn untuk ujian logik yang sama (singleplayer guna masa_respawn_semua).
	biome.set("masa_respawn_semua", 0.5)
	biome.set("masa_respawn_kecil", 0.2)
	biome.set("masa_respawn_besar", 0.3)
	# Reset timer yang sudah berjalan supaya tidak tunggu 5 minit.
	for ki in (biome.get("_koloni") as Array).size():
		var k: Dictionary = (biome.get("_koloni") as Array)[ki]
		k["masa_semua"] = 0.5
	await _tunggu(1200)
	_semak(_kira_lebah(biome) >= 26, "server: koloni dan lebah lahir semula selepas timer (%d)" % _kira_lebah(biome))
	_semak(_bil_spesies(biome, "ratu") == 3, "server: ratu lahir semula untuk setiap koloni (%d)" % _bil_spesies(biome, "ratu"))
	var pasif_selepas: bool = false
	for n in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n) and bool(n.get("pasif")):
			pasif_selepas = true
	_semak(not pasif_selepas, "server: sarang aktif semula selepas respawn")
	biome.queue_free()
	await _tunggu(60)

	# 3) Semua perubahan hanya aktif dalam mod server/klien; singleplayer kekal.
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	NetworkManager.seed_dunia = 0
	print("LULUS=%s" % lulus)
	get_tree().quit(0 if lulus else 1)
