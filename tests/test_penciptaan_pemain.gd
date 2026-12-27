extends Node2D

## Ujian regresi SP player creation (New Game):
## - Tekan New Game membuka skrin creation dahulu (menu utama + SaveMenu).
## - Teks pembuka, input nama berhad, jender, swatch kulit/rambut, style.
## - Preview bertukar ikut jender, warna kulit dan warna rambut (shader/tekstur).
## - Back membatalkan; Confirm menyimpan pilihan ke SaveManager dan masuk game.
## - Pilihan dipakai pada pemain dan kekal selepas simpan/muat.
## - Save lama tanpa medan profil kekal guna tingkah laku lama.

const PlayerCreationRef := preload("res://scene/ui/PlayerCreation.gd")
const ProfilRef := preload("res://scene/ui/ProfilPemain.gd")
const SaveMenuRef := preload("res://scene/ui/SaveMenu.gd")
const MENU_SCENE := preload("res://scene/main_menu/main_menu.tscn")
const PLAYER_SCENE := preload("res://scene/astro/astro2.tscn")
const EquipAuroraRef := preload("res://scene/astro/EquipAurora.gd")

const TEKS_BUKA := "You have been transferred to another world. Please state your name and your look."
const SLOT_UJI := "uji_cipta_pemain"

class SaveMenuUji extends SaveMenu:
	var pindah: bool = false
	func _pindah_ke_level() -> void:
		pindah = true
		await get_tree().process_frame

var lulus: bool = true
var _isyarat: Array = []

func _ready() -> void:
	NetworkManager.aktif = false
	NetworkManager.mod_server = false
	SaveManager.sesi_mp = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_jalan")

func _semak(syarat: bool, mesej: String) -> void:
	print(("LULUS  " if syarat else "GAGAL  ") + mesej)
	if not syarat:
		lulus = false

func _tunggu(ms: int) -> void:
	var akhir := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < akhir:
		await get_tree().process_frame

func _sama_warna(a, b: Color) -> bool:
	if not (a is Color):
		return false
	var c: Color = a as Color
	return absf(c.r - b.r) <= 0.03 and absf(c.g - b.g) <= 0.03 and absf(c.b - b.b) <= 0.03

func _tekan_tombol(akar: Node, nama: String) -> void:
	var b := akar.find_child(nama, true, false) as Button
	if b != null:
		b.pressed.emit()

func _isi_skrin(skrin: Control, nama: String, jantina: String, kulit: int, rambut: int, gaya: String) -> void:
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	input.text = nama
	input.text_changed.emit(nama)
	_tekan_tombol(skrin, "ButangPerempuan" if jantina == "perempuan" else "ButangLelaki")
	_tekan_tombol(skrin, "Kulit%d" % kulit)
	_tekan_tombol(skrin, "Rambut%d" % rambut)
	_tekan_tombol(skrin, "GayaPonytail" if gaya == ProfilRef.GAYA_PEREMPUAN else "GayaShort")

func _semak_geometri_cipta(skrin: Control, label: String, saiz_skrin: Vector2) -> void:
	var panel := skrin.find_child("Panel", true, false) as Control
	var susun := skrin.find_child("Susun", true, false) as VBoxContainer
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	var ada_skrol: bool = skrin.find_child("Skrol", true, false) != null \
		or not skrin.find_children("*", "ScrollContainer", true, false).is_empty()
	var ada: bool = panel != null and susun != null and mesej != null
	_semak(ada and not ada_skrol,
		label + "a: panel, susun dan mesej wujud tanpa ScrollContainer/scroll bar")
	if not ada:
		return
	var pr: Rect2 = panel.get_global_rect()
	var mr: Rect2 = mesej.get_global_rect()
	_semak(pr.size.distance_to(Vector2(276.0, 428.0)) <= 0.6,
		label + "b: saiz panel tetap 276 x 428 (%.1f x %.1f)" % [pr.size.x, pr.size.y])
	_semak(pr.position.x >= -0.5 and pr.position.y >= -0.5 \
			and pr.end.x <= saiz_skrin.x + 0.5 and pr.end.y <= saiz_skrin.y + 0.5,
		label + "c: panel berada sepenuhnya dalam skrin (panel %s skrin %s)"
		% [str(pr), str(saiz_skrin)])
	_semak(pr.position.y >= 50.0,
		label + "d: panel tidak masuk zon butang pause kanan atas (atas %.1f px)" % pr.position.y)
	_semak(absf(pr.position.x - (saiz_skrin.x - pr.size.x) * 0.5) <= 0.6,
		label + "e: panel tetap berpusat mendatar (x %.1f)" % pr.position.x)
	_semak(mr.position.y - pr.position.y >= 46.0 \
			and mr.position.x - pr.position.x >= 44.0 \
			and pr.end.x - mr.end.x >= 44.0,
		label + "f: mesej pembuka duduk dalam padding panel (kiri %.1f atas %.1f kanan %.1f)"
		% [mr.position.x - pr.position.x, mr.position.y - pr.position.y, pr.end.x - mr.end.x])
	_semak(mesej.get_line_count() <= 2,
		label + "g: ayat pembuka tidak melebihi dua baris (%d baris, tinggi %.1f)"
		% [mesej.get_line_count(), mr.size.y])
	var susun_ok: bool = true
	var sebelum: Rect2 = Rect2()
	var ada_sebelum: bool = false
	for anak in susun.get_children():
		if not (anak is Control) or not (anak as Control).visible:
			continue
		var cr: Rect2 = (anak as Control).get_global_rect()
		if cr.position.x < pr.position.x + 44.0 - 0.5 \
				or cr.end.x > pr.end.x - 44.0 + 0.5 \
				or cr.end.y > pr.end.y - 30.0 + 0.5:
			susun_ok = false
		if ada_sebelum and cr.position.y < sebelum.end.y - 0.5:
			susun_ok = false
		sebelum = cr
		ada_sebelum = true
	_semak(susun_ok,
		label + "h: semua kumpulan tidak bertindih dan kekal dalam padding panel")
	var aksi := skrin.find_child("BarisAksi", true, false) as Control
	var aksi_ok: bool = aksi != null and pr.end.y - aksi.get_global_rect().end.y >= 30.0
	_semak(aksi_ok, label + "i: Back dan Confirm berada di atas padding bawah panel (bawah %.1f)"
		% (pr.end.y - aksi.get_global_rect().end.y if aksi != null else -1.0))
	var butang_ok: bool = true
	for nod in skrin.find_children("*", "Button", true, false):
		var b := nod as Button
		if b == null or not b.is_visible_in_tree():
			continue
		var br: Rect2 = b.get_global_rect()
		if br.position.x < pr.position.x + 44.0 - 0.5 \
				or br.end.x > pr.end.x - 44.0 + 0.5 \
				or br.position.y < pr.position.y + 46.0 - 0.5 \
				or br.end.y > pr.end.y - 30.0 + 0.5:
			butang_ok = false
	_semak(butang_ok, label + "j: semua butang berada dalam padding panel")

func _uji_skrin_portrait() -> void:
	# Tiru skrin portrait iPhone 11 (logik kanvas 280 x 606).
	var sv := SubViewport.new()
	sv.name = "SubPortrait"
	sv.size = Vector2i(280, 606)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	var skrin := PlayerCreationRef.new()
	sv.add_child(skrin)
	await _tunggu(120)
	_semak(skrin.size.distance_to(Vector2(280.0, 606.0)) <= 1.0,
		"C17: skrin creation dalam viewport portrait (%.1f x %.1f)" % [skrin.size.x, skrin.size.y])
	_semak_geometri_cipta(skrin, "C17", Vector2(280.0, 606.0))
	sv.queue_free()
	await _tunggu(40)

func _uji_skrin_pc() -> void:
	# Tiru kanvas logik PC (tetingkap 1280 x 720, expand -> 853 x 480).
	var sv := SubViewport.new()
	sv.name = "SubPC"
	sv.size = Vector2i(853, 480)
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(sv)
	var skrin := PlayerCreationRef.new()
	sv.add_child(skrin)
	await _tunggu(120)
	_semak(skrin.size.distance_to(Vector2(853.0, 480.0)) <= 1.0,
		"C18: skrin creation dalam viewport PC (%.1f x %.1f)" % [skrin.size.x, skrin.size.y])
	_semak_geometri_cipta(skrin, "C18", Vector2(853.0, 480.0))
	sv.queue_free()
	await _tunggu(40)

func _uji_skrin_cipta() -> void:
	var lapis := CanvasLayer.new()
	lapis.layer = 300
	add_child(lapis)
	var skrin := PlayerCreationRef.new()
	lapis.add_child(skrin)
	await _tunggu(80)
	_semak(skrin.is_visible_in_tree() and skrin.size.x > 0.0 and skrin.size.y > 0.0,
		"C0: skrin player creation wujud dan memenuhi skrin (%s)" % str(skrin.size))
	var mesej := skrin.find_child("MesejPembuka", true, false) as Label
	_semak(mesej != null and mesej.text == TEKS_BUKA,
		"C1: teks pembuka tepat (%s)" % (mesej.text if mesej != null else "tiada"))
	var input := skrin.find_child("InputNama", true, false) as LineEdit
	_semak(input != null and input.max_length == ProfilRef.NAMA_MAKS
			and input.max_length >= 8 and input.max_length <= 24,
		"C2: input nama wujud dengan had panjang munasabah (%s)" % (str(input.max_length) if input != null else "tiada"))
	_semak(skrin.find_child("ButangLelaki", true, false) is Button
			and skrin.find_child("ButangPerempuan", true, false) is Button,
		"C3: pilihan jender lelaki/perempuan wujud")
	var jumlah_kulit: int = 0
	var jumlah_rambut: int = 0
	for i in ProfilRef.WARNA_KULIT.size():
		if skrin.find_child("Kulit%d" % i, true, false) is Button:
			jumlah_kulit += 1
	for i in ProfilRef.WARNA_RAMBUT.size():
		if skrin.find_child("Rambut%d" % i, true, false) is Button:
			jumlah_rambut += 1
	_semak(jumlah_kulit >= 3 and jumlah_rambut >= 3,
		"C4: swatch warna kulit (%d) dan warna rambut (%d) wujud" % [jumlah_kulit, jumlah_rambut])
	_semak(skrin.find_child("GayaShort", true, false) is Button
			and skrin.find_child("GayaPonytail", true, false) is Button,
		"C5: pilihan style rambut wujud (Short/Ponytail)")
	_semak_geometri_cipta(skrin, "C16", skrin.size)

	var pratonton := skrin.find_child("Pratonton", true, false) as TextureRect
	_semak(pratonton != null and pratonton.texture != null
			and pratonton.texture.resource_path.ends_with("kepala_87.png"),
		"C6: preview awal lelaki guna kepala rambut biru bersih (%s)"
		% (pratonton.texture.resource_path if pratonton != null and pratonton.texture != null else "tiada"))
	var mat := pratonton.material as ShaderMaterial if pratonton != null else null
	_semak(mat != null and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0))
			and _sama_warna(mat.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(0)),
		"C7: preview awal guna shader warna kulit/rambut lalai")
	if mat == null:
		lapis.queue_free()
		return

	# Swatch kulit dan rambut menukar parameter preview.
	_tekan_tombol(skrin, "Kulit3")
	await get_tree().process_frame
	_semak(_sama_warna(mat.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3)),
		"C8: pilih warna kulit menukar warna kulit preview")
	_tekan_tombol(skrin, "Rambut2")
	await get_tree().process_frame
	_semak(_sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2)),
		"C9: pilih warna rambut menukar warna rambut preview")

	# Jender perempuan: style pink dan warna rambut pink lalai.
	_tekan_tombol(skrin, "ButangPerempuan")
	await get_tree().process_frame
	_semak(pratonton.texture.resource_path.ends_with("kepala_86.png")
			and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(1)),
		"C10: pilih perempuan -> preview kepala rambut pink bersih (%s)" % pratonton.texture.resource_path)
	_tekan_tombol(skrin, "GayaShort")
	await get_tree().process_frame
	_semak(pratonton.texture.resource_path.ends_with("kepala_87.png")
			and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0)),
		"C11: pilih style Short -> kembali lelaki, rambut biru")
	_tekan_tombol(skrin, "GayaPonytail")
	await get_tree().process_frame
	_semak(pratonton.texture.resource_path.ends_with("kepala_86.png")
			and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(1)),
		"C12: pilih style Ponytail -> perempuan, rambut pink")

	# Back membatalkan.
	var batal: Array = [0]
	var cb_batal := func(): batal[0] += 1
	skrin.dibatalkan.connect(cb_batal)
	_tekan_tombol(skrin, "ButangKembali")
	await get_tree().process_frame
	_semak(batal[0] == 1, "C13: butang Back menghantar isyarat batal")

	# Isi pilihan akhir dan sahkan.
	var terima: Array = []
	var cb_sah := func(p: Dictionary): terima.append(p)
	skrin.disahkan.connect(cb_sah)
	_isi_skrin(skrin, "  Nadia  ", "perempuan", 3, 2, ProfilRef.GAYA_PEREMPUAN)
	await get_tree().process_frame
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	var profil: Dictionary = terima[0] if not terima.is_empty() else {}
	_semak(terima.size() == 1 and str(profil.get("nama_pemain", "")) == "Nadia"
			and str(profil.get("jantina", "")) == "perempuan"
			and int(profil.get("warna_kulit", -1)) == 3
			and int(profil.get("warna_rambut", -1)) == 2
			and str(profil.get("gaya_rambut", "")) == ProfilRef.GAYA_PEREMPUAN,
		"C14: Confirm menghantar pilihan lengkap (%s)" % str(profil))

	# Nama kosong tidak sahkan.
	terima.clear()
	input.text = "   "
	input.text_changed.emit("   ")
	_tekan_tombol(skrin, "ButangSahkan")
	await get_tree().process_frame
	_semak(terima.is_empty(), "C15: nama kosong tidak boleh disahkan")
	lapis.queue_free()
	await _tunggu(40)

func _uji_menu_utama() -> void:
	var menu := MENU_SCENE.instantiate()
	add_child(menu)
	await _tunggu(120)
	var btn_baru := menu.find_child("PermainanBaru", true, false) as Button
	_semak(btn_baru != null, "M0: butang New Game menu utama wujud")
	if btn_baru == null:
		menu.queue_free()
		return
	btn_baru.pressed.emit()
	await _tunggu(80)
	var skrin := menu.find_child("PlayerCreation", true, false) as Control
	_semak(skrin != null and skrin.is_visible_in_tree(),
		"M1: tekan New Game membuka skrin creation dahulu")
	if skrin != null:
		_tekan_tombol(skrin, "ButangKembali")
		await _tunggu(80)
	_semak(menu.find_child("PlayerCreation", true, false) == null,
		"M2: Back menutup skrin creation dan kekal di menu utama")
	menu.queue_free()
	await _tunggu(60)

func _uji_savemenu() -> void:
	var sm := SaveMenuUji.new()
	sm.mod_semasa = SaveMenuRef.MOD_MENU
	add_child(sm)
	await _tunggu(100)
	sm.call("_tanya_baru")
	await get_tree().process_frame
	sm.call("_dialog_ya")
	await _tunggu(80)
	var skrin := sm.find_child("PlayerCreation", true, false) as Control
	_semak(skrin != null and skrin.is_visible_in_tree() and not sm.pindah,
		"S0: New Game dalam SaveMenu membuka skrin creation dahulu")
	if skrin == null:
		sm.queue_free()
		return
	_tekan_tombol(skrin, "ButangKembali")
	await _tunggu(60)
	_semak(sm.find_child("PlayerCreation", true, false) == null and not sm.pindah
			and bool(sm.get("_hub").visible),
		"S1: Back dari creation kembali ke hub menu tanpa masuk game")
	sm.call("_tanya_baru")
	await get_tree().process_frame
	sm.call("_dialog_ya")
	await _tunggu(80)
	skrin = sm.find_child("PlayerCreation", true, false) as Control
	if skrin == null:
		_semak(false, "S2: skrin creation dibuka semula")
		sm.queue_free()
		return
	_isi_skrin(skrin, "Nadia", "perempuan", 3, 2, ProfilRef.GAYA_PEREMPUAN)
	await get_tree().process_frame
	_tekan_tombol(skrin, "ButangSahkan")
	await _tunggu(120)
	_semak(sm.pindah and not SaveManager.profil_penciptaan.is_empty()
			and str(SaveManager.profil_penciptaan.get("nama_pemain", "")) == "Nadia"
			and str(SaveManager.profil_penciptaan.get("jantina", "")) == "perempuan"
			and int(SaveManager.profil_penciptaan.get("warna_kulit", -1)) == 3
			and int(SaveManager.profil_penciptaan.get("warna_rambut", -1)) == 2
			and str(SaveManager.profil_penciptaan.get("gaya_rambut", "")) == ProfilRef.GAYA_PEREMPUAN
			and SaveManager.slot_aktif == "",
		"S2: Confirm menyimpan pilihan ke SaveManager dan meneruskan ke level (%s)"
		% str(SaveManager.profil_penciptaan))
	sm.queue_free()
	await _tunggu(60)

func _uji_pakai_dan_simpan() -> void:
	# Pilihan yang disahkan dipasang pada pemain baharu.
	var p := Node2D.new()
	add_child(p)
	# Laluan spawn_local sebenar: data_player kosong -> pakai profil menunggu.
	SaveManager.pakai_data_player(p)
	_semak(str(p.get_meta("nama_pemain", "")) == "Nadia"
			and EquipAuroraRef.jantina(p) == "perempuan"
			and int(p.get_meta("warna_kulit", -1)) == 3
			and int(p.get_meta("warna_rambut", -1)) == 2
			and str(p.get_meta("gaya_rambut", "")) == ProfilRef.GAYA_PEREMPUAN,
		"P0: pilihan player creation dipasang pada pemain baharu")
	p.queue_free()

	# Visual cut-out guna PNG bersih + shader warna profile.
	var pv := PLAYER_SCENE.instantiate() as Node2D
	pv.set_meta("local", true)
	add_child(pv)
	await _tunggu(120)
	pv.add_to_group("Player")
	var sm_node := pv.get_node_or_null("StateMachine")
	if sm_node != null:
		sm_node.set_physics_process(false)
	EquipAuroraRef.pastikan_visual(pv)
	SaveManager.pakai_profil_penciptaan(pv)
	await _tunggu(140)
	var vis := pv.get_node_or_null("AuroraVisual")
	var cut := vis.get_node_or_null("CutoutVisual") as Node2D if vis != null else null
	var kepala := cut.get_node_or_null("CutKepala") as Sprite2D if cut != null else null
	var tex_path: String = kepala.texture.resource_path if kepala != null and kepala.texture != null else ""
	var mat := kepala.material as ShaderMaterial if kepala != null else null
	_semak(kepala != null and kepala.visible and tex_path.ends_with("kepala_86.png")
			and mat != null
			and _sama_warna(mat.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(3))
			and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(2)),
		"P1: CutKepala guna PNG pink bersih dan shader warna pilihan (%s)" % tex_path)
	if mat != null:
		pv.set_meta("warna_kulit", 0)
		pv.set_meta("warna_rambut", 0)
		await _tunggu(80)
		_semak(_sama_warna(mat.get_shader_parameter("warna_kulit"), ProfilRef.warna_kulit_ke(0))
				and _sama_warna(mat.get_shader_parameter("warna_rambut"), ProfilRef.warna_rambut_ke(0)),
			"P2: perubahan warna kulit/rambut nampak pada visual pemain")
		# Kembalikan pilihan asal untuk ujian simpan.
		SaveManager.pakai_profil_penciptaan(pv)
		await _tunggu(60)

	# Simpan ke slot: player_data mesti simpan semua pilihan.
	SaveManager.hapus_slot(SLOT_UJI)
	var simpan: bool = SaveManager.simpan_ke_slot(SLOT_UJI)
	var fail: Dictionary = SaveManager._baca_fail_slot(SaveManager._laluan_slot(SLOT_UJI))
	var pd: Dictionary = fail.get("player_data", {}) if typeof(fail.get("player_data", {})) == TYPE_DICTIONARY else {}
	_semak(simpan and str(pd.get("nama_pemain", "")) == "Nadia"
			and str(pd.get("jantina", "")) == "perempuan"
			and int(pd.get("warna_kulit", -1)) == 3
			and int(pd.get("warna_rambut", -1)) == 2
			and str(pd.get("gaya_rambut", "")) == ProfilRef.GAYA_PEREMPUAN
			and int(pd.get("kepala", -1)) == 86,
		"P3: simpan SP menyimpan pilihan player creation (%s)" % str(pd))
	pv.queue_free()
	await _tunggu(80)

	# Muat semula: pilihan kekal pada pemain.
	SaveManager.tetapkan_slot(SLOT_UJI)
	SaveManager.load_game(get_tree().current_scene)
	var p2 := Node2D.new()
	add_child(p2)
	SaveManager.pakai_data_player(p2)
	_semak(str(p2.get_meta("nama_pemain", "")) == "Nadia"
			and EquipAuroraRef.jantina(p2) == "perempuan"
			and int(p2.get_meta("warna_kulit", -1)) == 3
			and int(p2.get_meta("warna_rambut", -1)) == 2
			and str(p2.get_meta("gaya_rambut", "")) == ProfilRef.GAYA_PEREMPUAN
			and EquipAuroraRef.kepala(p2) == 86,
		"P4: load SP memulihkan pilihan player creation pada pemain")
	p2.queue_free()

	# Keserasian save lama tanpa medan profil: visual lama dikekalkan.
	SaveManager.data_player = {"pos_x": 12.0, "pos_y": 34.0, "kepala": 88, "jantina": "perempuan"}
	var p_lama := Node2D.new()
	add_child(p_lama)
	SaveManager.pakai_data_player(p_lama)
	_semak(EquipAuroraRef.jantina(p_lama) == "perempuan" and EquipAuroraRef.kepala(p_lama) == 88
			and not p_lama.has_meta("gaya_rambut") and not p_lama.has_meta("warna_kulit"),
		"P5: save lama tanpa profil dimuat tanpa menimpa pilihan kepala lama")
	_semak(absf(p_lama.global_position.x - 12.0) <= 0.1 and absf(p_lama.global_position.y - 34.0) <= 0.1,
		"P6: posisi pemain save lama kekal")
	p_lama.queue_free()

	# Bersihkan fail ujian.
	SaveManager.hapus_slot(SLOT_UJI)
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.profil_penciptaan = {}
	await _tunggu(40)

func _jalan() -> void:
	await get_tree().process_frame
	await _uji_skrin_cipta()
	await _uji_skrin_portrait()
	await _uji_skrin_pc()
	await _uji_menu_utama()
	await _uji_savemenu()
	await _uji_pakai_dan_simpan()
	SaveManager.slot_aktif = ""
	SaveManager.data_player = {}
	SaveManager.profil_penciptaan = {}
	NetworkManager.aktif = false
	await get_tree().process_frame
	print("MOD=SP LULUS=%s" % str(lulus))
	get_tree().quit(0 if lulus else 1)
