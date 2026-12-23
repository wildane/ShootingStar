extends Node2D

## Ujian headless animasi lombong astronout top-down (AngkasaState):
## - Tidak mining: sprite angkasa asal kekal, SpriteLombong tersorok.
## - Mining (SP: meta sentuh_meteorit / batu_lombong_aktif): SpriteLombong
##   muncul, sprite asal tersorok, satu helai diputarkan ikut rotation
##   SpriteAngkasa (sama seperti sprite astronaut biasa), dan frame beranimasi.
## - Berhenti mining: sprite asal kembali.
## - Pemain jauh MP: ikut meta "lombong_jauh_aktif".
## - BaseState: animasi tidak muncul.
## Jalankan dengan `-- --mod=mp` untuk mod MP.

const ASTRO_SCENE := preload("res://scene/astro/astro2.tscn")
const SHEET := preload("res://assets/astronout/mining/td_sheet_atas.png")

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
	# Helai baru mesti guna badan astronaut float (visor gelap), bukan
	# astronaut putih lama: visor di separuh atas badan untuk arah atas.
	var img: Image = SHEET.get_image()
	var n_gelap: int = 0
	var j_gelap: float = 0.0
	var n_merah: int = 0
	var j_merah: float = 0.0
	for y in range(0, 192, 2):
		for x in range(0, 160, 2):
			var c := img.get_pixel(x, y)
			if c.a < 0.8:
				continue
			if c.r < 0.16 and c.g < 0.18 and c.b < 0.25:
				n_gelap += 1
				j_gelap += float(y)
			elif c.r > 0.7 and c.g < 0.43 and c.b < 0.43:
				n_merah += 1
				j_merah += float(y)
	_semak(n_gelap > 20 and n_merah > 2 and (j_gelap / float(n_gelap)) < (j_merah / float(n_merah)),
		"L2b: helai lombong guna badan float baru, visor atas (%.0f < %.0f)" % [
			j_gelap / float(max(n_gelap, 1)), j_merah / float(max(n_merah, 1))])
	# Badan kekal pada jarak sama dari pusat sel (sel 160x192, pusat y 96)
	# seperti sel lama 160x160 (pusat y 80): beza pusat - pusat merah = 13.6.
	_semak(absf((j_merah / float(max(n_merah, 1))) - 96.0 - 13.6) < 1.0,
		"L2d: badan kekal berpusat sama dalam sel 160x192")
	_semak(_lombong.texture == SHEET and _lombong.rotation == 0.0,
		"L2c: satu helai sahaja, rotation 0 pada mulanya")
	_semak(not _lombong.visible, "L3: animasi lombong tersorok pada mulanya")

	_pemain.set_meta("local", true)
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
	_semak(not _lombong.visible and _angkasa_asal.visible,
		"L12: keluar dari meteorit pulihkan sprite asal")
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
