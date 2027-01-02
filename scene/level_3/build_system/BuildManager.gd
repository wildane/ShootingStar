extends Node

const JADUAL := preload("res://scene/level_3/build_system/JadualPerabot.gd")
const ResearchStorageRef := preload("res://scene/level_3/build_system/research_table/ResearchStorage.gd")

# Panel placement (ikon + nama + Rotate + Cancel).
var panel_penempatan = null

# ==========================================================
# 📊 CENTRAL MANAGEMENT VARIABLES
# ==========================================================
var hologram_aktif: Node2D = null
var laluan_objek_sebenar: String = ""

var mod_pembinaan: bool = false

# Laluan preview yang sedang aktif, untuk kesan "tekan butang bangunan sama".
var laluan_preview_semasa: String = ""

# true = input terakhir dari mouse (desktop) / false = sentuhan (telefon).
# Versi mouse: klik = bina, klik kanan = batal, jadi butang ✓/✗ tak perlu.
var guna_mouse: bool = not DisplayServer.is_touchscreen_available()
var boleh_terima_sentuhan: bool = false
var posisi_jari_terakhir: Vector2 = Vector2.ZERO

# Sentuhan: jari yang sedang mengheret preview, dan jumlah jarak heretekan
# untuk bezakan "heret" (gerak) dengan "tap" (sahkan bina).
var jari_bina: int = -1
var jari_aktif: int = -1
var jarak_heretan: float = 0.0
# Titik sentuh mula dan posisi preview mula. Posisi sasaran dikira daripada
# titik ini, bukan daripada preview yang sudah di-snap, supaya drag kecil
# (contoh 2-4 px setiap event iPhone) tidak hilang kena snap grid.
var _drag_mula_skrin: Vector2 = Vector2.ZERO
var _drag_asal_hologram: Vector2 = Vector2.ZERO
var _mula_jari_bina: Vector2 = Vector2.ZERO
const JARAK_TAP_MAKS: float = 14.0

# true bila sentuhan bermula atas UI terapung preview (butang ✓/✗, senarai bahan).
# Sentuhan macam ini milik butang, bukan isyarat bina.
var _tekan_atas_ui_preview: bool = false

# ==========================================================
# 🏗️ CONSTRUCTION INITIALIZATION
# ==========================================================
## Pemain dalam kapal tidak boleh mula/akses mod bina perabot (SP dan MP).
func _dalam_kapal_bina() -> bool:
	return KetukanDunia.pemain_dalam_kapal(self)

func mulakan_pembinaan(laluan_preview: String, laluan_actual: String, _nama_group: String = ""):
	if _dalam_kapal_bina():
		tamatkan_pembinaan()
		return
	if _perabot_terkunci_research(laluan_preview):
		tamatkan_pembinaan()
		return
	# 1. Bersihkan sebarang mod binaan lama yang tersangkut
	tamatkan_pembinaan()

	# Hanya satu sistem bina boleh aktif: tutup mod bina tile (BuildGrid)
	# supaya plan lantai/dinding tidak berjalan serentak dengan perabot.
	_tutup_mod_grid()
	
	# NOTA: Kita tidak lagi mengambil butang confirm/cancel statik lama dari current_scene
	# kerana skrip fabricator_preview kini sudah mempunyai butang terapungnya sendiri.
	
	laluan_objek_sebenar = laluan_actual
	
	# 2. Muat turun dan spawn hologram preview
	var scene_preview = load(laluan_preview)
	if scene_preview:
		hologram_aktif = scene_preview.instantiate()

		# Preview ini kekal di dunia sebagai rancangan selepas diletak. Laluan
		# scene-nya disimpan supaya SaveManager boleh mencipta semula plan yang
		# sama semasa load.
		hologram_aktif.scene_file_path = laluan_preview
		
		# Masukkan fail bangunan sebenar ke dalam variabel export hologram secara dinamik
		if "fail_bangunan_sebenar_tscn" in hologram_aktif:
			hologram_aktif.fail_bangunan_sebenar_tscn = laluan_actual
		
		var y_sort_container = get_tree().current_scene.get_node_or_null("Y_Sort_Container")
		if y_sort_container and is_instance_valid(y_sort_container):
			y_sort_container.add_child(hologram_aktif)
		else:
			get_tree().current_scene.add_child(hologram_aktif)
	else:
		print("BuildManager Error: Gagal memuatkan preview scene -> ", laluan_preview)
		return
		
	# Ingat preview mana yang aktif (butang bangunan guna ini untuk batal/tukar)
	laluan_preview_semasa = laluan_preview

	# 3. Letakkan posisi hologram tepat di tengah-tengah kamera/skrin view
	var pusat_kamera = Vector2.ZERO
	var kamera = get_viewport().get_camera_2d()
	
	if kamera and is_instance_valid(kamera):
		pusat_kamera = kamera.get_screen_center_position()
	else:
		var saiz_viewport = get_viewport().get_visible_rect().size
		pusat_kamera = get_tree().current_scene.get_global_transform().affine_inverse() * (saiz_viewport / 2)
		
	if hologram_aktif:
		if not guna_mouse:
			# Telefon: preview mula di tengah skrin, pemain heret untuk pindah
			_letak_hologram(pusat_kamera)
		else:
			# Desktop/mouse: terus letak preview bawah kursor mouse (kalau ada)
			var pos_mouse = get_viewport().get_mouse_position()
			if get_viewport().get_visible_rect().has_point(pos_mouse):
				_letak_hologram(_skrin_ke_dunia(pos_mouse))
			else:
				_letak_hologram(pusat_kamera)
		
	# Versi mouse: tak perlu butang ✓/✗ (klik = bina, klik kanan = batal)
	sembunyi_butang_hologram()
	_tunjuk_panel_penempatan()

	posisi_jari_terakhir = get_viewport().get_mouse_position()
	jari_bina = -1
	jari_aktif = -1
	jarak_heretan = 0.0
	_drag_mula_skrin = Vector2.ZERO
	_drag_asal_hologram = Vector2.ZERO
	_mula_jari_bina = Vector2.ZERO
	_tekan_atas_ui_preview = false
	
	mod_pembinaan = true
	
	# Mengelakkan pepijat (bug) klik berganda pada skrin peranti pintar
	boleh_terima_sentuhan = false
	get_tree().create_timer(0.2).timeout.connect(func(): boleh_terima_sentuhan = true)

## Perabot yang perlu research: jangan benarkan bina sebelum unlock.
func _perabot_terkunci_research(laluan_preview: String) -> bool:
	return laluan_preview.contains("BeeHive") and not ResearchStorageRef.ada_unlock_sesi(ResearchStorageRef.ID_BEE_HIVE)

# Tutup mod bina tile (BuildGrid) jika sedang aktif. BuildGrid dicari
# melalui kumpulan supaya BuildManager tidak bergantung pada laluan nod.
func _tutup_mod_grid() -> void:
	for grid in get_tree().get_nodes_in_group("BuildGrid"):
		if grid.has_method("tutup_mod"):
			grid.tutup_mod()

# ==========================================================
# 🛡️ JARING KESELAMATAN
# ==========================================================
# Kalau preview hilang sendiri (butang ✓/✗ terapung, queue_free dari tempat
# lain), jangan biar mod pembinaan tersangkut. Kalau tersangkut, player
# terkunci tak boleh gerak sampai butang build ditekan.
func _process(_delta: float) -> void:
	if _dalam_kapal_bina():
		if mod_pembinaan:
			batal_pembinaan()
		return
	if mod_pembinaan and not is_instance_valid(hologram_aktif):
		tamatkan_pembinaan()

# ==========================================================
# 🎮 SCREEN INPUT DRAG & TOUCH (Kekal Ikut Logik Asal)
# ==========================================================
func _input(event: InputEvent):
	if LapisanPanelUI.ui_dikunci(self):
		return
	# PC: R putar preview 90° ikut jam.
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R or event.physical_keycode == KEY_R:
			if mod_pembinaan and is_instance_valid(hologram_aktif):
				putar_preview()
				get_viewport().set_input_as_handled()
			return
	# Pengesanan jari sentuhan mesti berlaku walaupun sebelum tempoh cooldown
	# tamat atau preview belum siap, supaya delta drag pertama tidak dikira
	# daripada posisi lama (punca preview lompat jauh).
	if event is InputEventScreenTouch:
		if event.pressed:
			jari_aktif = event.index
			posisi_jari_terakhir = event.position
			_drag_mula_skrin = event.position
			if mod_pembinaan and is_instance_valid(hologram_aktif):
				_drag_asal_hologram = hologram_aktif.global_position
				_tekan_atas_ui_preview = _kena_ui_preview(event.position) or _kena_panel(event.position)
			else:
				_tekan_atas_ui_preview = false
		elif event.index == jari_aktif:
			jari_aktif = -1
		return
	if event is InputEventScreenDrag:
		if not mod_pembinaan or not is_instance_valid(hologram_aktif):
			return
		if jari_aktif < 0:
			# Sentuhan mula sebelum mod letak aktif: ambil posisi jari semasa
			# tanpa menggerakkan preview.
			jari_aktif = event.index
			posisi_jari_terakhir = event.position
			_drag_mula_skrin = event.position
			_drag_asal_hologram = hologram_aktif.global_position
			return
		if event.index != jari_aktif:
			return
		if _tekan_atas_ui_preview or _kena_panel(event.position):
			posisi_jari_terakhir = event.position
			return
		var jarak_skrin = event.position - _drag_mula_skrin
		if jarak_skrin.length_squared() <= 0.0:
			return
		var jarak_dunia = get_viewport().get_canvas_transform().affine_inverse().basis_xform(jarak_skrin)
		# Sentiasa kira daripada posisi preview semasa sentuhan mula; grid snap
		# hanya untuk paparan dan tidak memakan baki gerakan kecil.
		_letak_hologram(_drag_asal_hologram + jarak_dunia)
		var gerak_event: float = (event.position - posisi_jari_terakhir).length()
		jarak_heretan += gerak_event
		posisi_jari_terakhir = event.position
		return
	# Pada telefon, sentuhan turut menjana event mouse maya. Abaikan mouse maya
	# itu supaya kawalan sentuhan (heret preview + tap sahkan) yang digunakan.
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		if DisplayServer.is_touchscreen_available() and Input.is_emulating_mouse_from_touch():
			return
		guna_mouse = true
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		guna_mouse = false

	if not mod_pembinaan or not is_instance_valid(hologram_aktif) or not boleh_terima_sentuhan:
		return

	# --- VERSI MOUSE: preview ikut kursor terus (tak perlu heret) ---
	if event is InputEventMouseMotion:
		ikut_mouse(event.position)
		return

	# --- VERSI MOUSE: klik kiri = BINA, klik kanan = BATAL ---
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			batal_pembinaan()
			get_viewport().set_input_as_handled()
			return

		if event.button_index == MOUSE_BUTTON_LEFT:
			# Klik atas UI (panel build / butang) jangan jadi binaan.
			# Pada telefon input sampai sebagai mouse maya, jadi semakan UI
			# preview kena dibuat di sini juga - bukan di _unhandled_input sahaja.
			if get_viewport().gui_get_hovered_control() == null and not _kena_ui_preview(event.position) and not _kena_panel(event.position):
				ikut_mouse(event.position)
				cuba_bina()
				get_viewport().set_input_as_handled()
		return

func _unhandled_input(event: InputEvent) -> void:
	if LapisanPanelUI.ui_dikunci(self):
		return
	if _dalam_kapal_bina() or not mod_pembinaan or not is_instance_valid(hologram_aktif) or not boleh_terima_sentuhan:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if jari_bina != -1:
				return
			jari_bina = event.index
			_mula_jari_bina = event.position
			posisi_jari_terakhir = event.position
			jarak_heretan = 0.0
			if _kena_ui_preview(event.position):
				_tekan_atas_ui_preview = true
		elif event.index == jari_bina:
			jari_bina = -1
			# Tap ringkas (bukan heret) = letak bangunan di posisi preview.
			# Tap yang bermula atas butang ✓/✗ atau senarai bahan preview
			# bukan isyarat bina, walaupun jari bergeser sedikit.
			# Bandingkan juga posisi lepas dengan posisi tekan: jika event drag
			# hilang/diabaikan, jari yang bergerak jauh tetap bukan tap.
			var jarak_akhir: float = maxf(jarak_heretan, event.position.distance_to(_mula_jari_bina))
			var atas_ui: bool = _tekan_atas_ui_preview or _kena_ui_preview(event.position)
			_tekan_atas_ui_preview = false
			if jarak_akhir < JARAK_TAP_MAKS and not atas_ui:
				cuba_bina()
		return

# Sentuhan pada UI terapung preview (butang ✓/✗ dan senarai bahan) tak boleh
# dikira sebagai tap untuk bina. Tanpa semakan ini, tekan ✓ akan terus
# membina bangunan di posisi preview juga.
func _kena_ui_preview(pos_skrin: Vector2) -> bool:
	if not is_instance_valid(hologram_aktif) or not ("bekas_ui_utama" in hologram_aktif):
		return false
	var bekas = hologram_aktif.bekas_ui_utama
	if not is_instance_valid(bekas):
		return false
	return _kena_control(bekas, pos_skrin)

func _kena_control(nod: Control, pos_skrin: Vector2) -> bool:
	if not is_instance_valid(nod) or not nod.is_visible_in_tree():
		return false
	if nod.get_global_rect().has_point(_skrin_ke_dunia(pos_skrin)):
		return true
	for anak in nod.get_children():
		if anak is Control and _kena_control(anak, pos_skrin):
			return true
	return false

# Sembunyi butang ✓/✗ pada hologram (kekalkan senarai bahan)
func sembunyi_butang_hologram() -> void:
	if not guna_mouse or not is_instance_valid(hologram_aktif):
		return
	if "bekas_butang" in hologram_aktif and is_instance_valid(hologram_aktif.bekas_butang):
		hologram_aktif.bekas_butang.visible = false

# Tap/klik di posisi semasa meletakkan RANCANGAN (hijau), bukan terus membina.
# Bahan tidak ditolak di sini: pemain kena dekat perabot dan tekan Build dalam
# kad supaya bahan tak habis semata-mata kerana preview tersalah letak.
func cuba_bina() -> void:
	if _dalam_kapal_bina() or not is_instance_valid(hologram_aktif):
		return

	var boleh: bool = true
	if "boleh_pasang" in hologram_aktif:
		boleh = hologram_aktif.boleh_pasang

	if not boleh:
		# Bunyi tolakan yang sama macam plan wall/floor, supaya tap di tempat
		# tidak sah terasa ditolak dan bukan sekadar tiada tindak balas.
		_bunyi_gagal()
		print("Bina: tak boleh di sini (merah)")
		return

	var rancangan = hologram_aktif.get("rancangan")
	if not (rancangan is Node) or not rancangan.has_method("mulakan"):
		print("Bina: preview ini tiada sistem rancangan")
		return

	# mulakan() gagal bila tapak sudah diduduki rancangan lain (tak boleh
	# bertindih). Preview kekal dalam mod bina supaya pemain boleh pindahkan.
	if not bool(rancangan.mulakan()):
		_bunyi_gagal()
		print("Bina: tempat ini sudah ada rancangan lain")
		return
	lepas_preview_rancangan()

# Bunyi "rancang_gagal" di posisi preview: isyarat tap ditolak kerana tempat
# itu merah (bukan di atas lantai, kena halangan atau bertindih plan lain).
func _bunyi_gagal() -> void:
	if not is_instance_valid(hologram_aktif):
		return
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("mainkan_di"):
		sfx.mainkan_di("rancang_gagal", hologram_aktif.global_position, -7.0)

# Butang bangunan: tekan jenis yang SAMA = batal, jenis LAIN = tukar preview.
func tukar_atau_batal_pembinaan(laluan_preview: String, laluan_actual: String) -> void:
	if _dalam_kapal_bina():
		return
	if mod_pembinaan and laluan_preview_semasa == laluan_preview:
		batal_pembinaan()
		return
	mulakan_pembinaan(laluan_preview, laluan_actual)

# Batal binaan (klik kanan mouse)
func batal_pembinaan() -> void:
	if is_instance_valid(hologram_aktif) and hologram_aktif.has_method("_on_butang_cancel_pressed"):
		hologram_aktif._on_butang_cancel_pressed()
	tamatkan_pembinaan()

# Tukar posisi skrin (mouse) kepada posisi dunia (ikut kamera)
func _skrin_ke_dunia(pos_skrin: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * pos_skrin

# Preview ikut kursor mouse. Berhenti ikut bila kursor di atas UI
# (butang confirm/cancel terapung) supaya butang tu boleh ditekan.
func ikut_mouse(pos_skrin: Vector2) -> void:
	if not is_instance_valid(hologram_aktif):
		return
	if get_viewport().gui_get_hovered_control() != null:
		return
	_letak_hologram(_skrin_ke_dunia(pos_skrin))

# Letak preview di posisi grid yang disnap (tengah footprint).
func _letak_hologram(pos: Vector2) -> void:
	if not is_instance_valid(hologram_aktif):
		return
	JADUAL.letak_preview(hologram_aktif, pos)

func _kena_panel(pos_skrin: Vector2) -> bool:
	if panel_penempatan == null or not is_instance_valid(panel_penempatan):
		return false
	if not panel_penempatan.visible:
		return false
	if panel_penempatan.has_method("klik_di"):
		return bool(panel_penempatan.call("klik_di", pos_skrin))
	return false

func _pastikan_panel_penempatan() -> void:
	if panel_penempatan != null and is_instance_valid(panel_penempatan):
		return
	var skrip = load("res://scene/level_3/build_system/PanelPenempatan.gd")
	if skrip == null:
		return
	panel_penempatan = skrip.new()
	panel_penempatan.name = "PanelPenempatan"
	add_child(panel_penempatan)
	panel_penempatan.connect("rotate_ditekan", putar_preview)
	panel_penempatan.connect("batal_ditekan", batal_ke_senarai)

func _tunjuk_panel_penempatan() -> void:
	if not is_instance_valid(hologram_aktif):
		return
	_pastikan_panel_penempatan()
	if panel_penempatan == null:
		return
	var info: Dictionary = JADUAL.info_preview(hologram_aktif)
	panel_penempatan.call("tunjuk", str(info.get("nama", "Furniture")), info.get("ikon") as Texture2D)

func _sembunyi_panel_penempatan() -> void:
	if panel_penempatan != null and is_instance_valid(panel_penempatan):
		if panel_penempatan.has_method("sembunyi"):
			panel_penempatan.call("sembunyi")

## Putar preview 90° ikut jam (butang Rotate / kekunci R).
func putar_preview() -> void:
	if not mod_pembinaan or not is_instance_valid(hologram_aktif):
		return
	if hologram_aktif.has_method("putar_90"):
		hologram_aktif.call("putar_90")
	else:
		JADUAL.putar_preview(hologram_aktif)

## Butang Cancel panel placement: tutup placement dan buka semula senarai perabot.
func batal_ke_senarai() -> void:
	batal_pembinaan()
	var bs = get_tree().get_first_node_in_group("BuildSystem")
	if bs != null and bs.has_method("buka_semula_senarai"):
		bs.call("buka_semula_senarai")

# ==========================================================
# 🔨 CLEANUP & TERMINATION
# ==========================================================
# Tamat mod bina TANPA memadam nod preview: nod itu kekal sebagai rancangan
# hijau yang boleh disentuh bila pemain dekat.
func lepas_preview_rancangan() -> void:
	mod_pembinaan = false
	boleh_terima_sentuhan = false
	laluan_preview_semasa = ""
	jari_bina = -1
	jari_aktif = -1
	jarak_heretan = 0.0
	_drag_mula_skrin = Vector2.ZERO
	_drag_asal_hologram = Vector2.ZERO
	_mula_jari_bina = Vector2.ZERO
	_sembunyi_panel_penempatan()
	hologram_aktif = null

func tamatkan_pembinaan():
	mod_pembinaan = false
	boleh_terima_sentuhan = false
	laluan_preview_semasa = ""
	jari_bina = -1
	jari_aktif = -1
	jarak_heretan = 0.0
	_drag_mula_skrin = Vector2.ZERO
	_drag_asal_hologram = Vector2.ZERO
	_mula_jari_bina = Vector2.ZERO
	_sembunyi_panel_penempatan()
	
	# Padam hologram preview jika ia masih aktif di dalam babak
	if is_instance_valid(hologram_aktif):
		hologram_aktif.queue_free()
	hologram_aktif = null
