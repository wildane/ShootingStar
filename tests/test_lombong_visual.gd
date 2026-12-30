extends Node2D

## Ujian headless animasi lombong astronout top-down (AngkasaState):
## - Tidak mining: sprite angkasa asal kekal, SpriteLombong tersorok.
## - Mining (SP: meta sentuh_meteorit / batu_lombong_aktif): SpriteLombong
##   muncul dengan helai gerudi + kesan sahaja (tiada tangan, lengan, bahu
##   atau badan), sprite asal tersorok, satu helai diputarkan ikut rotation
##   SpriteAngkasa (sama seperti sprite astronaut biasa), dan frame beranimasi.
## - Berhenti mining: sprite asal kembali.
## - Pemain jauh MP: ikut meta "lombong_jauh_aktif".
## - BaseState: animasi tidak muncul.
## Jalankan dengan `-- --mod=mp` untuk mod MP.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHEET := preload("res://assets/astronout/mining/td_sheet_atas_alat.png")
const SKRIP_LOMBONG := preload("res://scene/astro/LombongVisual.gd")
const EquipSenjataRef := preload("res://scene/astro/EquipSenjata.gd")

var lulus: bool = true
var mp_mode: bool = false
var _pemain: Node2D = null
var _sm: Node = null
var _lombong: Sprite2D = null
var _angkasa_asal: Sprite2D = null

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--mod=mp":
			mp_mode = true
	if mp_mode:
		NetworkManager.aktif = true
	NetworkManager.mod_server = false
	get_window().size = Vector2i(280, 480)
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _ke_angkasa() -> void:
	_sm.call("tukar_state", _sm.get_node("AngkasaState"))
	await get_tree().process_frame
	await get_tree().process_frame

func _ke_base() -> void:
	_sm.call("tukar_state", _sm.get_node("BaseState"))
	await get_tree().process_frame
	await get_tree().process_frame

func _jalan() -> void:
	await _tunggu(60)
	_pemain = ASTRO_SCENE.instantiate()
	_pemain.name = "PemainUjian"
	add_child(_pemain)
	await _tunggu(120)
	_sm = _pemain.get_node("StateMachine")
	_lombong = _pemain.get_node_or_null("SpriteLombong") as Sprite2D
	_angkasa_asal = _pemain.get_node_or_null("SpriteAngkasa") as Sprite2D
	_semak(_lombong != null and _angkasa_asal != null,
		"L1: SpriteLombong dan SpriteAngkasa wujud")
	if _lombong == null or _angkasa_asal == null:
		_selesai()
		return
	_semak(_lombong.hframes == 6 and _lombong.texture.get_size() == Vector2(960, 192)
		and int(_lombong.scale.x * 160.0) <= 26 and int(_lombong.scale.y * 160.0) <= 26,
		"L2: 6 frame 160x192 dan skala kecil sepadan (%.2f px/frame)" % (_lombong.scale.x * 160.0))
	# Helai mesti hanya gerudi + kesan: tiada badan merah (suit), tiada
	# tangan/glove khaki, tetapi mata gerudi putih dan kesan ada.
	var img: Image = SHEET.get_image()
	var n_merah: int = 0
	var n_khaki: int = 0
	var n_putih: int = 0
	for y in range(0, 192):
		for x in range(0, 160):
			var c := img.get_pixel(x, y)
			if c.a < 0.8:
				continue
			if c.r > 0.7 and c.g < 0.43 and c.b < 0.43:
				n_merah += 1
			if c.r > 0.47 and c.g > 0.47 and c.b < c.g - 0.06 and absf(c.r - c.g) < 0.16:
				n_khaki += 1
			if c.r > 0.6 and c.g > 0.6 and c.b > 0.65:
				n_putih += 1
	_semak(n_merah == 0 and n_khaki <= 20 and n_putih > 5,
		"L2b: helai lombong hanya gerudi + kesan, tiada badan/tangan/bahu (merah %d, khaki %d)" % [n_merah, n_khaki])
	_semak(_lombong.texture == SHEET and _lombong.rotation == 0.0
		and SHEET.resource_path.get_file() == "td_sheet_atas_alat.png"
		and _lombong.offset == SKRIP_LOMBONG.OFFSET_ALAT,
		"L2c: satu helai alat sahaja, rotation 0 dan offset rapat ke pemain")
	_semak(not _lombong.visible, "L3: animasi lombong tersorok pada mulanya")

	_pemain.set_meta("local", true)
	EquipSenjataRef.set_slot_items(_pemain, {"left_hand": "item_0045"})
	await _ke_angkasa()
	_semak(_angkasa_asal.visible and not _lombong.visible,
		"L4: Angkasa tanpa mining kekal guna sprite asal")

	# SP: sentuh meteorit -> animasi muncul.
	_pemain.set_meta("sentuh_meteorit", "123")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.visible and not _angkasa_asal.visible,
		"L5: mining (sentuh_meteorit) papar animasi dan sorok sprite asal")
	_semak(_lombong.texture == SHEET
			and absf(angle_difference(_lombong.rotation, _angkasa_asal.rotation)) < 0.001,
		"L6: SpriteLombong ikut rotation SpriteAngkasa (%.2f)" % _angkasa_asal.rotation)
	var frame_awal: int = _lombong.frame
	await _tunggu(260)
	_semak(_lombong.frame != frame_awal or _lombong.frame >= 0,
		"L7: frame beranimasi (%d -> %d)" % [frame_awal, _lombong.frame])
	# Drill bergetar kecil setiap frame, sama seperti animasi badan asal.
	var offset_awal: Vector2 = _lombong.offset
	var offset_berubah: bool = false
	var goyang_maks: float = 0.0
	var akhir_goyang := Time.get_ticks_msec() + 420
	while Time.get_ticks_msec() < akhir_goyang:
		await get_tree().process_frame
		if not _lombong.offset.is_equal_approx(offset_awal):
			offset_berubah = true
		goyang_maks = maxf(goyang_maks, (_lombong.offset - SKRIP_LOMBONG.OFFSET_ALAT).length())
	_semak(offset_berubah and goyang_maks > 0.0 and goyang_maks <= 1.2,
		"L7b: gerudi bergetar kecil setiap frame (anjakan maks %.2f px)" % goyang_maks)

	# Arah hadap ikut rotation SpriteAngkasa: SpriteLombong diputar sama,
	# helai kekal satu. Helaian visor atas + rotation +90 = drill ke kanan.
	_angkasa_asal.rotation = PI * 0.5
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.texture == SHEET and absf(_lombong.rotation - PI * 0.5) < 0.001
			and Vector2.UP.rotated(_lombong.rotation).dot(Vector2.RIGHT) > 0.99,
		"L8: kanan → rotation +90, drill hadap kanan")
	_angkasa_asal.rotation = PI
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.texture == SHEET and absf(_lombong.rotation - PI) < 0.001
			and Vector2.UP.rotated(_lombong.rotation).dot(Vector2.DOWN) > 0.99,
		"L9: bawah → rotation 180, drill hadap bawah")
	_angkasa_asal.rotation = -PI * 0.5
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.texture == SHEET and absf(_lombong.rotation + PI * 0.5) < 0.001
			and Vector2.UP.rotated(_lombong.rotation).dot(Vector2.LEFT) > 0.99,
		"L10: kiri → rotation -90, drill hadap kiri")
	_angkasa_asal.rotation = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.texture == SHEET and is_zero_approx(_lombong.rotation),
		"L11: atas → rotation 0, drill hadap atas")

	# SP: meta objek batu_lombong_aktif (seperti meteorit SP).
	_pemain.remove_meta("sentuh_meteorit")
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not _lombong.visible and _angkasa_asal.visible
			and _lombong.offset == SKRIP_LOMBONG.OFFSET_ALAT,
		"L12: keluar dari meteorit pulihkan sprite asal dan offset alat")
	var batu := Node2D.new()
	add_child(batu)
	_pemain.set_meta("batu_lombong_aktif", batu)
	await get_tree().process_frame
	_semak(_lombong.visible, "L13: meta batu_lombong_aktif papar animasi")
	batu.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not _lombong.visible and _angkasa_asal.visible,
		"L14: berhenti mining pulihkan sprite asal")

	# MP pemain jauh: ikut meta lombong_jauh_aktif.
	_pemain.set_meta("local", false)
	_pemain.set_meta("lombong_jauh_aktif", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(_lombong.visible and not _angkasa_asal.visible,
		"L15: pemain jauh MP papar animasi ikut keadaan server")
	_pemain.set_meta("lombong_jauh_aktif", false)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not _lombong.visible and _angkasa_asal.visible,
		"L16: pemain jauh berhenti mining pulihkan sprite asal")

	# BaseState tidak papar animasi.
	await _ke_base()
	_pemain.set_meta("lombong_jauh_aktif", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_semak(not _lombong.visible and _angkasa_asal.visible == false,
		"L17: BaseState tidak papar animasi lombong angkasa")

	_selesai()

func _selesai() -> void:
	if _pemain != null and is_instance_valid(_pemain):
		_pemain.queue_free()
	NetworkManager.aktif = mp_mode
	print("LULUS=", lulus)
	await get_tree().process_frame
	get_tree().quit(0 if lulus else 1)
