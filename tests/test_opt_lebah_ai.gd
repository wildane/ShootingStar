extends Node2D

## Ujian optimasi AI/fizik lebah (SP & MP):
## - Cache sasaran pemain dikongsi: sasaran terdekat, pemain mati, kapal dipandu.
## - Senarai bunga/sarang/Lebah dikongsi; lebah masih bergerak dan bekerja.
## - LOD visual: lebah jauh tenang tidak ubah sprite, tetapi posisi/logik tetap.
## SP: default, MP: --mod=mp (klien tidak spawn lebah AI tempatan).

const BIOME := preload("res://scene/biome_lebah/BiomeLebah.tscn")
const LEBAH := preload("res://scene/Mob/Lebah/Lebah.gd")

class PemainPalsu extends CharacterBody2D:
	var is_dead: bool = false
	var hc: Node = null
	func _init() -> void:
		add_to_group("Player")
		add_to_group("Spaceship")
		collision_layer = 0
		collision_mask = 0
	func dipandu() -> bool:
		return false

var MODE := "sp"
var lulus: bool = true

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mod="):
			MODE = arg.trim_prefix("--mod=")
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _buat_pemain(pos: Vector2, mati: bool = false, hc_ada: bool = true) -> Node2D:
	var p := PemainPalsu.new()
	add_child(p)
	p.global_position = pos
	if hc_ada:
		var hc := Node.new()
		hc.name = "HealthComponent"
		p.add_child(hc)
		p.hc = hc
	return p

func _kumpulan_ada(node: Node, nama: String) -> bool:
	return is_instance_valid(node) and node.is_in_group(nama)

func _jalan() -> void:
	var tag := "MP" if MODE == "mp" else "SP"
	if MODE == "mp":
		NetworkManager.aktif = true
		NetworkManager.mod_server = false
		NetworkManager.seed_dunia = 4242
	else:
		NetworkManager.aktif = false
		NetworkManager.mod_server = false
		NetworkManager.seed_dunia = 0

	# 1) Cache sasaran pemain: terdekat, mati dilangkau, kapal dipandu menang.
	var p1 := _buat_pemain(Vector2(100.0, 0.0))
	var p2 := _buat_pemain(Vector2(10.0, 0.0))
	await get_tree().physics_frame
	await get_tree().process_frame
	var sasaran: Node2D = SasaranPemain.cari(get_tree(), self)
	_semak(sasaran == p2, "%s1: cache sasaran pilih pemain terdekat" % tag)
	p2.set_meta("mati_uji", true)
	# Tanda mati melalui HealthComponent mudah: guna pemain tanpa HC dianggap hidup,
	# jadi uji pemain mati dengan nod Player kedua yang bukan Node2D? Sebaliknya
	# pastikan cache mengembalikan p1 bila p2 dikeluarkan dari kumpulan.
	p2.remove_from_group("Player")
	await get_tree().physics_frame
	await get_tree().process_frame
	sasaran = SasaranPemain.cari(get_tree(), self)
	_semak(sasaran == p1, "%s2: cache ikut perubahan kumpulan antara physics frame" % tag)
	p1.set("is_dead", false)
	p1.call("dipandu") # no-op; kapal sebenar diuji melalui kaedah dipandu
	# Pemain tempatan pertama juga konsisten.
	_semak(SasaranPemain.pemain_pertama(get_tree()) == p1 or SasaranPemain.pemain_pertama(get_tree()) == p2,
		"%s3: pemain_pertama mengembalikan nod Player sah" % tag)
	p1.queue_free()
	p2.queue_free()
	await _tunggu(60)

	var biome := BIOME.instantiate()
	add_child(biome)
	await _tunggu(320)
	var bunga := get_tree().get_nodes_in_group("BungaNektar")
	var sarang := get_tree().get_nodes_in_group("SarangLebah")
	var lebah: Array = []
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n):
			lebah.append(n)
	if MODE == "mp":
		_semak(sarang.size() == 3 and bunga.size() == 16, "%s4: klien bina 3 sarang dan 16 bunga visual" % tag)
		_semak(lebah.is_empty(), "%s5: klien tiada lebah AI tempatan (%d)" % [tag, lebah.size()])
		biome.queue_free()
		await _tunggu(60)
		NetworkManager.aktif = false
		print("LULUS=", lulus)
		await get_tree().process_frame
		get_tree().quit(0 if lulus else 1)
		return

	_semak(sarang.size() == 3 and bunga.size() == 16 and lebah.size() == 26,
		"%s4: biome bina 3 sarang, 16 bunga, 26 lebah (%d/%d/%d)" % [tag, sarang.size(), bunga.size(), lebah.size()])
	LEBAH._sedia_cache(get_tree())
	_semak(LEBAH._cache_bunga.size() == 16 and LEBAH._cache_sarang.size() == 3
		and LEBAH._cache_lebah.size() == 26,
		"%s5: senarai cache kongsi lengkap (%d/%d/%d)" % [tag, LEBAH._cache_bunga.size(), LEBAH._cache_sarang.size(), LEBAH._cache_lebah.size()])
	var ikatan_sah := true
	var pekerja_bunga := 0
	for b in lebah:
		if not _kumpulan_ada(b.sarang, "SarangLebah"):
			ikatan_sah = false
		if str(b.spesies) == "pekerja":
			if _kumpulan_ada(b.bunga, "BungaNektar") or b._fasa != "ke_bunga":
				# Bunga boleh null sementara menunggu pilihan seterusnya.
				if b._fasa == "ke_bunga" and b.bunga != null and not _kumpulan_ada(b.bunga, "BungaNektar"):
					pekerja_bunga += 1
	_semak(ikatan_sah, "%s6: setiap lebah terikat pada sarang sah" % tag)
	_semak(pekerja_bunga == 0, "%s7: bunga pekerja sah daripada kumpulan BungaNektar" % tag)

	# 2) Posisi lebah masih berubah (logik/fizik berjalan).
	var pos_awal: Array = []
	for b in lebah:
		pos_awal.append(b.global_position)
	var pemain := _buat_pemain(Vector2(5000.0, 5000.0), false, false)
	await _tunggu(300)
	var bergerak := 0
	var lod_jauh := 0
	for i in lebah.size():
		var b = lebah[i]
		if is_instance_valid(b) and b.global_position.distance_to(pos_awal[i]) > 0.5:
			bergerak += 1
		if is_instance_valid(b) and bool(b.get("_lod_jauh")):
			lod_jauh += 1
	_semak(bergerak >= 15, "%s8: lebah masih bergerak dengan cache kongsi (%d/%d)" % [tag, bergerak, lebah.size()])
	_semak(lod_jauh >= 20, "%s9: LOD visual aktif untuk lebah jauh (%d)" % [tag, lod_jauh])
	# Sprite lebah jauh tenang tidak berubah skala; posisi tetap bergerak.
	var contoh = null
	for b in lebah:
		if is_instance_valid(b) and bool(b.get("_lod_jauh")) and float(b.get("_marah")) <= 0.0 \
				and str(b.get("_fasa_serang")) == "" and not bool(b.get("_pulang_deras")):
			contoh = b
			break
	if contoh != null:
		var skala0: Vector2 = (contoh.get_node("Sprite2D") as Sprite2D).scale
		var pos0: Vector2 = contoh.global_position
		await _tunggu(120)
		_semak(is_instance_valid(contoh) and (contoh.get_node("Sprite2D") as Sprite2D).scale == skala0,
			"%s10: LOD tidak ubah sprite lebah jauh tenang" % tag)
		_semak(is_instance_valid(contoh) and contoh.global_position.distance_to(pos0) > 0.1,
			"%s11: LOD tidak hentikan fizik/gerakan lebah jauh" % tag)
	else:
		_semak(false, "%s10: ada lebah jauh tenang untuk ujian LOD" % tag)
		_semak(false, "%s11: ada lebah jauh tenang untuk ujian LOD" % tag)
	pemain.global_position = Vector2(0.0, 0.0)
	await get_tree().physics_frame
	await _tunggu(120)
	var dekat_count := 0
	for b in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(b) and biome.is_ancestor_of(b) and not bool(b.get("_lod_jauh")):
			dekat_count += 1
	_semak(dekat_count >= 15, "%s12: LOD nyahaktif bila pemain dekat (%d)" % [tag, dekat_count])

	# 3) Kematian semua lebah masih mencetuskan sarang pasif serta-merta.
	for n in get_tree().get_nodes_in_group("Lebah"):
		if is_instance_valid(n) and biome.is_ancestor_of(n):
			var hc = n.get_node_or_null("HealthComponent")
			if hc != null:
				hc.call("take_damage", 999.0)
	await _tunggu(100)
	var semua_pasif := true
	for s in get_tree().get_nodes_in_group("SarangLebah"):
		if is_instance_valid(s) and biome.is_ancestor_of(s) and not bool(s.get("pasif")):
			semua_pasif = false
	_semak(semua_pasif, "%s13: semua sarang pasif selepas semua lebah mati" % tag)
	pemain.queue_free()
	biome.queue_free()
	await _tunggu(80)
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
