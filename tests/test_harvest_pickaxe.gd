extends Node2D

## Ujian pickaxe harvest mayat (SP: default, MP: -- --mod=mp):
## H1-H11: komponen AlatVisual papar lembaran pickaxe base/space (alat + kesan
##        sahaja, tiada tangan/lengan/bahu/glove) yang betul,
##        ikut rotation sprite aktif (base 0 darjah, Angkasa +180 darjah),
##        timing frame tepat, modul sama boleh tukar mod_aksi lombong/harvest,
##        dan pemain jauh MP ikut arah hadap yang sama.
## M1-M6: harvest mayat SP guna arah hadap +/- 60 darjah + margin detection
##        yang sama dengan mining (boleh mula depan, tidak bila belakang/sisi
##        atau luar margin).
## P1-P5: laluan MP guna helper yang sama, meta visual harvest dipasang/dibuang,
##        dan pemain jauh dapat meta harvest_jauh_aktif.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const MAYAT_HUSK := preload("res://scene/Mob/MayatHusk.tscn")
const SHEET_BASE := preload("res://assets/astronout/harvest/pickaxe_swing_base_alat.png")
const SHEET_SPACE := preload("res://assets/astronout/harvest/pickaxe_swing_space_alat.png")
const ALAT_SCRIPT := preload("res://scene/astro/AlatVisual.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

var lulus: bool = true
var mp_mode: bool = false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
		NetworkManager.is_ready = true
		NetworkManager.mod_server = false
		NetworkManager.user_id = "1"
	call_deferred("_jalan")


func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false


func _tunggu_fizik(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _tunggu_proses(n: int = 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _buat_mayat(pos: Vector2, jumlah: int = 2) -> Node2D:
	var mayat: Node2D = MAYAT_HUSK.instantiate()
	mayat.set("jumlah_harvest", jumlah)
	mayat.set("masa_muncul", 0.0)
	mayat.set("sela_harvest", 1.0)
	add_child(mayat)
	mayat.global_position = pos
	mayat.set_process(false)
	return mayat


func _jalan() -> void:
	# --- H: komponen visual pickaxe ---
	var astro: Node2D = ASTRO_SCENE.instantiate()
	add_child(astro)
	await _tunggu_proses(4)
	astro.set_meta("local", true)
	# Harvest kini wajib Pickaxe dalam Left Hand / Right Hand.
	EquipSenjataRef.set_slot_items(astro, {"right_hand": "item_0044"})
	var bentuk_pemain := (astro.get_node("CollisionShape2D") as CollisionShape2D).shape as CapsuleShape2D
	var jejari_pemain: float = bentuk_pemain.radius if bentuk_pemain != null else 4.0735
	# Mayat radius 12 + jejari kepala pemain + margin 8 px.
	var jarak_dalam: float = 12.0 + jejari_pemain + 6.0
	var jarak_luar: float = 12.0 + jejari_pemain + 9.0
	var sm = astro.get_node("StateMachine")
	var alat := astro.get_node_or_null("SpriteAlat") as Sprite2D
	var spr_base := astro.get_node_or_null("SpriteBase") as Sprite2D
	var spr_angkasa := astro.get_node_or_null("SpriteAngkasa") as Sprite2D
	_semak(alat != null and alat.get_script() == ALAT_SCRIPT,
		"H1: SpriteAlat guna komponen AlatVisual")
	if alat == null:
		_selesai()
		return
	_semak(alat.texture == SHEET_BASE and SHEET_BASE.get_size() == Vector2(4800, 620)
			and SHEET_SPACE.get_size() == Vector2(4800, 620) and alat.hframes == 12
			and SHEET_BASE.resource_path.get_file() == "pickaxe_swing_base_alat.png"
			and SHEET_SPACE.resource_path.get_file() == "pickaxe_swing_space_alat.png",
		"H2: lembaran pickaxe 12 frame 400x620 setiap satu (%s)" % str(alat.texture.get_size()))
	var n_merah_s := 0
	var n_kayu_s := 0
	for tex_s in [SHEET_BASE, SHEET_SPACE]:
		var im_s: Image = tex_s.get_image()
		for y in range(0, im_s.get_height(), 2):
			for x in range(0, im_s.get_width(), 2):
				var c := im_s.get_pixel(x, y)
				if c.a < 0.8:
					continue
				if c.r > 0.7 and c.g < 0.43 and c.b < 0.43:
					n_merah_s += 1
				if c.r > 0.45 and c.r < 0.75 and c.g > 0.3 and c.g < 0.55 and c.b < 0.3:
					n_kayu_s += 1
	_semak(n_merah_s == 0 and n_kayu_s > 500,
		"H2b: helai pickaxe hanya alat + kesan, tiada tangan/bahu/badan (merah %d, kayu %d)" % [n_merah_s, n_kayu_s])
	_semak(absf(alat.scale.x - 0.037) < 0.0001 and absf(alat.scale.y - 0.037) < 0.0001,
		"H3: skala pickaxe sama dengan sprite astronout (0.037)")
	_semak(alat.offset == ALAT_SCRIPT.OFFSET_HARVEST,
		"H3b: offset kapak rapat ke pemain (%s)" % str(alat.offset))
	_semak(not alat.visible, "H4: pickaxe tersorok bila tidak harvest")
	var tempoh: Array = alat.get("tempoh_frame")
	var jumlah_tempoh := 0.0
	for t in tempoh:
		jumlah_tempoh += float(t)
	_semak(tempoh.size() == 12 and absf(float(tempoh[0]) - 0.035) < 0.0001
			and absf(float(tempoh[1]) - 0.0275) < 0.0001
			and absf(float(tempoh[2]) - 0.025) < 0.0001
			and absf(float(tempoh[3]) - 0.0225) < 0.0001
			and absf(float(tempoh[4]) - 0.0175) < 0.0001
			and absf(float(tempoh[11]) - 0.0175) < 0.0001,
		"H5: timing frame 35/27.5/25/22.5 ms dan 17.5 ms untuk s04-s11")
	_semak(absf(jumlah_tempoh - 0.25) < 0.0001,
		"H5a: satu ayunan penuh = 0.25 saat = 4 ketukan kapak sesaat (jumlah %.3f s)" % jumlah_tempoh)

	# Timing bingkai tepat (modul diuji tanpa process automatik).
	alat.set_process(false)
	var bingkai_ok := true
	for pasangan in [[0.0, 0], [0.034, 0], [0.036, 1], [0.061, 1], [0.063, 2],
			[0.086, 2], [0.088, 3], [0.109, 3], [0.111, 4], [0.126, 4],
			[0.128, 5], [0.144, 5], [0.146, 6], [0.161, 6], [0.163, 7],
			[0.179, 7], [0.181, 8], [0.196, 8], [0.198, 9], [0.214, 9],
			[0.216, 10], [0.231, 10], [0.233, 11], [0.249, 11], [0.251, 0]]:
		var b: int = int(alat.call("_bingkai_pada", float(pasangan[0])))
		if b != int(pasangan[1]):
			bingkai_ok = false
			print("  timing ", pasangan[0], " dapat ", b, " jangka ", pasangan[1])
	_semak(bingkai_ok, "H5b: bingkai bertukar ikut tempoh yang ditetapkan dan berulang")

	# BaseState: meta mayat -> lembaran base (ada kaki, tiada jet).
	var mayat_tanda := Node2D.new()
	add_child(mayat_tanda)
	spr_base.rotation = 0.7
	astro.set_meta("mayat_harvest_aktif", mayat_tanda)
	alat.call("_process", 0.01)
	_semak(alat.visible and alat.texture == SHEET_BASE and not spr_base.visible
			and absf(alat.rotation - spr_base.rotation) < 0.001,
		"H6: BaseState papar lembaran base, ikut rotation SpriteBase, sorok SpriteBase")
	alat.call("_process", 0.04)
	_semak(alat.frame == 1, "H6b: animasi pickaxe bergerak ke frame 1 selepas 35 ms")
	alat.call("_process", 0.30)
	var bingkai_sebelum_ketuk: int = alat.frame
	alat.call("tanda_ketukan")
	_semak(bingkai_sebelum_ketuk != 0 and alat.frame == 0 and is_zero_approx(float(alat.get("_masa"))),
		"H6c: tanda_ketukan mula semula ayunan dari frame 0 (segerak popup +1)")

	# AngkasaState: lembaran space (api kecil, tiada kaki).
	sm.call("tukar_state", sm.get_node("AngkasaState"))
	await _tunggu_proses(2)
	spr_angkasa.rotation = PI * 0.5
	alat.call("_process", 0.01)
	_semak(alat.visible and alat.texture == SHEET_SPACE and not spr_angkasa.visible
			and absf(angle_difference(alat.rotation, PI * 0.5 + PI)) < 0.001
			and alat.frame == 0,
		"H7: AngkasaState papar lembaran space, rotation ikut SpriteAngkasa + 180 darjah, sorok SpriteAngkasa")
	astro.remove_meta("mayat_harvest_aktif")
	alat.call("_process", 0.01)
	_semak(not alat.visible and spr_angkasa.visible,
		"H8: selesai harvest pulihkan sprite Angkasa asal")

	# Modul sama boleh tukar kepada aksi lombong (tanpa logik baharu).
	alat.set("mod_aksi", "lombong")
	EquipSenjataRef.set_slot_items(astro, {"right_hand": "item_0045"})
	var batu_tanda := Node2D.new()
	add_child(batu_tanda)
	astro.set_meta("batu_lombong_aktif", batu_tanda)
	alat.call("_process", 0.01)
	_semak(alat.visible and not spr_angkasa.visible,
		"H9: komponen sama boleh dipakai untuk mod_aksi lombong")
	astro.remove_meta("batu_lombong_aktif")
	alat.call("_process", 0.01)
	_semak(not alat.visible and spr_angkasa.visible,
		"H9b: mod_aksi lombong pulihkan sprite asal bila berhenti")
	alat.set("mod_aksi", "harvest")
	EquipSenjataRef.set_slot_items(astro, {"right_hand": "item_0044"})
	mayat_tanda.queue_free()
	batu_tanda.queue_free()

	# Pemain jauh MP: lembaran dan offset arah hadap sama seperti pemain tempatan.
	# Angkasa: SpriteAngkasa menghadap bawah (rotation PI), pickaxe space
	# menghadap bawah pada rotation 0, jadi hasil akhir mesti 0 (bukan PI).
	astro.set_meta("local", false)
	spr_angkasa.rotation = PI
	astro.set_meta("harvest_jauh_aktif", true)
	alat.call("_process", 0.01)
	_semak(alat.visible and alat.texture == SHEET_SPACE
			and absf(angle_difference(alat.rotation, 0.0)) < 0.001,
		"H10: pemain jauh MP Angkasa ikut arah hadap (depan bawah, bukan terbalik)")
	astro.set_meta("harvest_jauh_aktif", false)
	alat.call("_process", 0.01)
	sm.call("tukar_state", sm.get_node("BaseState"))
	await _tunggu_proses(2)
	spr_base.rotation = PI * 0.5
	astro.set_meta("harvest_jauh_aktif", true)
	alat.call("_process", 0.01)
	_semak(alat.visible and alat.texture == SHEET_BASE
			and absf(angle_difference(alat.rotation, PI * 0.5)) < 0.001,
		"H11: pemain jauh MP Base ikut rotation SpriteBase")
	astro.set_meta("harvest_jauh_aktif", false)
	alat.call("_process", 0.01)
	astro.set_meta("local", true)

	# --- M: harvest mayat SP (hanya mod SP) ---
	if not mp_mode:
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu_proses(2)
		var mayat := _buat_mayat(Vector2(0.0, 100.0), 2)
		await _tunggu_proses(1)
		# Jarak dalam margin 8 px: jejari mayat 12 + jejari kepala + 6. Depan = bawah.
		astro.global_position = Vector2(0.0, 100.0 - jarak_dalam)
		spr_base.rotation = 0.0
		await _tunggu_fizik(2)
		mayat.call("_process", 0.01)
		_semak(int(mayat.call("baki_harvest")) == 1
				and astro.has_meta("mayat_harvest_aktif")
				and astro.get_meta("mayat_harvest_aktif") == mayat,
			"M1: SP base depan dalam margin mula harvest serta-merta (baki 2 -> %d)"
			% int(mayat.call("baki_harvest")))
		# Pusing belakang (atas): tidak harvest.
		spr_base.rotation = PI
		mayat.call("_process", 1.1)
		_semak(int(mayat.call("baki_harvest")) == 1 and not astro.has_meta("mayat_harvest_aktif"),
			"M2: SP mengadap belakang tidak harvest (baki kekal 1)")
		# Bahu/sisi kanan: tidak harvest.
		spr_base.rotation = -PI * 0.5
		mayat.call("_process", 1.1)
		_semak(int(mayat.call("baki_harvest")) == 1 and not astro.has_meta("mayat_harvest_aktif"),
			"M3: SP bahu/sisi tidak harvest")
		# Luar margin 8 px: jejari 12 + jejari kepala + 9.
		astro.global_position = Vector2(0.0, 100.0 - jarak_luar)
		spr_base.rotation = 0.0
		mayat.call("_process", 0.01)
		_semak(int(mayat.call("baki_harvest")) == 1 and not astro.has_meta("mayat_harvest_aktif"),
			"M4: SP di luar margin detection tidak harvest")
		# Depan semula dalam margin: harvest terakhir habiskan mayat.
		astro.global_position = Vector2(0.0, 100.0 - jarak_dalam)
		mayat.call("_process", 0.01)
		_semak(int(mayat.call("baki_harvest")) == 0 and mayat.is_queued_for_deletion()
				and not astro.has_meta("mayat_harvest_aktif"),
			"M5: SP depan semula habiskan harvest dan lepas meta")
		await _tunggu_proses(1)

		# AngkasaState: arah hadap pakai SpriteAngkasa (atas pada rotation 0).
		sm.call("tukar_state", sm.get_node("AngkasaState"))
		await _tunggu_proses(2)
		var mayat2 := _buat_mayat(Vector2(0.0, 300.0), 2)
		await _tunggu_proses(1)
		astro.global_position = Vector2(0.0, 300.0 - jarak_dalam)
		spr_angkasa.rotation = PI # hadap bawah
		mayat2.call("_process", 0.01)
		_semak(int(mayat2.call("baki_harvest")) == 1
				and astro.has_meta("mayat_harvest_aktif"),
			"M6: SP Angkasa depan dalam margin mula harvest (baki 2 -> 1)")
		spr_angkasa.rotation = 0.0 # hadap atas (belakang)
		mayat2.call("_process", 1.1)
		_semak(int(mayat2.call("baki_harvest")) == 1 and not astro.has_meta("mayat_harvest_aktif"),
			"M6b: SP Angkasa mengadap belakang berhenti harvest")
		mayat2.queue_free()
		await _tunggu_proses(1)
	else:
		# --- P: laluan MP guna helper dan meta yang sama ---
		sm.call("tukar_state", sm.get_node("BaseState"))
		await _tunggu_proses(2)
		var mayat_mp := _buat_mayat(Vector2(0.0, 500.0), 2)
		mayat_mp.set_meta("dari_server", true)
		await _tunggu_proses(1)
		var mw := Node2D.new()
		mw.set_script(load("res://scene/level_3/MultiplayerWorld.gd"))
		add_child(mw)
		mw.set_physics_process(false)
		mw.set_process(false)
		mw.set("_mayat_server", {"9": mayat_mp})
		mw.set("_sentuh_mayat", {})
		astro.global_position = Vector2(0.0, 500.0 - jarak_dalam)
		spr_base.rotation = 0.0
		await _tunggu_fizik(1)
		mw.call("_kemas_kini_harvest_mayat")
		_semak(astro.has_meta("mayat_harvest_aktif")
				and astro.get_meta("mayat_harvest_aktif") == mayat_mp,
			"P1: MP depan dalam margin tanda mayat_harvest_aktif (sama SP)")
		spr_base.rotation = PI
		mw.call("_kemas_kini_harvest_mayat")
		_semak(not astro.has_meta("mayat_harvest_aktif"),
			"P2: MP mengadap belakang tidak harvest")
		spr_base.rotation = -PI * 0.5
		mw.call("_kemas_kini_harvest_mayat")
		_semak(not astro.has_meta("mayat_harvest_aktif"),
			"P3: MP bahu/sisi tidak harvest")
		astro.global_position = Vector2(0.0, 500.0 - jarak_luar)
		spr_base.rotation = 0.0
		mw.call("_kemas_kini_harvest_mayat")
		_semak(not astro.has_meta("mayat_harvest_aktif"),
			"P4: MP di luar margin detection tidak harvest")
		astro.global_position = Vector2(0.0, 500.0 - jarak_dalam)
		mw.call("_kemas_kini_harvest_mayat")
		_semak(astro.has_meta("mayat_harvest_aktif"),
			"P4b: MP depan semula dalam margin harvest semula")
		# Pemain jauh: kesan server pasang meta harvest_jauh_aktif dan pickaxe
		# pemain jauh ikut arah hadap sprite base yang betul.
		var jauh: Node2D = ASTRO_SCENE.instantiate()
		jauh.set_meta("local", false)
		add_child(jauh)
		await _tunggu_proses(2)
		var jauh_alat := jauh.get_node_or_null("SpriteAlat") as Sprite2D
		var jauh_base := jauh.get_node_or_null("SpriteBase") as Sprite2D
		jauh_alat.set_process(false)
		jauh_base.rotation = -PI * 0.5
		mw.set("_pemain_jauh", {"2": jauh})
		mw.call("_main_kesan_mayat_harvest", {
			"id": 9, "baki": 1, "oleh": 2, "sela_harvest": 1.0, "x": 0.0, "y": 500.0,
		})
		jauh_alat.call("_process", 0.01)
		_semak(bool(jauh.get_meta("harvest_jauh_aktif", false))
				and jauh_alat.visible and jauh_alat.texture == SHEET_BASE
				and absf(angle_difference(jauh_alat.rotation, -PI * 0.5)) < 0.001,
			"P5: MP pemain jauh dapat animasi pickaxe dan rotation ikut arah hadap")
		jauh.queue_free()
		mayat_mp.queue_free()
		mw.queue_free()
		await _tunggu_proses(1)

	astro.queue_free()
	await _tunggu_proses(1)
	_selesai()


func _selesai() -> void:
	if mp_mode:
		NetworkManager.aktif = false
		NetworkManager.is_ready = false
		NetworkManager.user_id = ""
	print("MOD=%s LULUS=%s" % ["MP" if mp_mode else "SP", str(lulus)])
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
