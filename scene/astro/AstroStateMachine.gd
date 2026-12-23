extends Node
class_name AstroStateMachine

@export var state_awal: Node
var state_sekarang: Node

# ==========================================================
# KAWALAN SENTUH MERENTAS STATE
# Pertukaran state berlaku ketika jari masih menekan skrin (masuk/keluar
# asteroid). Data di sini dikekalkan supaya state baru boleh menyambung
# semula joystick dan sasaran click-to-move tanpa pemain angkat jari.
# ==========================================================
var jari_tertekan: Dictionary = {}  # index -> posisi skrin semasa
var pusat_jari: Dictionary = {}     # index -> posisi mula tekan
var jari_joystick: int = -1
# True selepas sentuhan sebenar diterima: tetikus tiruan web diabaikan.
var _touch_device: bool = false
## Sandaran lepas jari fizikal: GUI Control/Button HUD boleh menelan event
## lepas sebelum _input, jadi pantau status butang aktif Input setiap fizik.
var _pantau_lepas_fizikal: bool = false
var _tekan_fizikal_dilihat: bool = false

var sasaran_lama_ada: bool = false
var sasaran_lama_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	await get_parent().ready
	
	# Berikan rujukan Astro2 kepada semua state anak
	for child in get_children():
		if child is AstroAntaramuka:
			child.astro = get_parent()
	
	# Paksa aktifkan state awal
	if state_awal:
		tukar_state(state_awal)
	else:
		# Jika terlepas pandang di Inspector, kita paksa ambil anak pertama (BaseState)
		if get_child_count() > 0:
			tukar_state(get_child(0))

# Sentuhan boleh "tersangkut" bila SceneTree dipause (menu) atau tetingkap
# hilang fokus: event lepas jari tidak sampai ke state, jadi index lama kekal.
# Kosongkan semua rekod sentuhan supaya joystick tidak rosak selepas menu.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED, NOTIFICATION_UNPAUSED, \
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, CanvasItem.NOTIFICATION_VISIBILITY_CHANGED:
			_kosongkan_semua_sentuhan()

# Buang semua state sentuhan (state machine + state aktif) dan hentikan player.
func _kosongkan_semua_sentuhan() -> void:
	jari_tertekan.clear()
	pusat_jari.clear()
	jari_joystick = -1
	sasaran_lama_ada = false
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false
	# Sapu semua state (state aktif, anak StateMachine dan adik-beradik di
	# bawah pemain), bukan state aktif sahaja, supaya state tidak aktif yang
	# masih menyimpan sentuhan basi tidak bangkit semula.
	var calon: Array = []
	if state_sekarang:
		calon.append(state_sekarang)
	for anak in get_children():
		calon.append(anak)
	var induk := get_parent()
	if induk:
		for adik in induk.get_children():
			if adik != self:
				calon.append(adik)
	for nod in calon:
		if nod.has_method("kosongkan_kawalan_sentuh"):
			nod.kosongkan_kawalan_sentuh()

# Dipanggil kamera bila cubitan dua jari bermula: cubitan hanya untuk zoom,
# jadi joystick dan click-to-move dibatalkan supaya player tidak bergerak.
func batal_kawalan_sentuh() -> void:
	_kosongkan_semua_sentuhan()
	if get_parent() is CharacterBody2D:
		get_parent().velocity = Vector2.ZERO

# Kamera sedang dalam mod cubit (zoom dua jari). Hanya sekat gerak bila
# benar-benar ada >=2 jari pada kamera; pinch_mode lama tanpa jari (web/Safari)
# tidak boleh menyekat satu jari pemain.
func _cubit_aktif() -> bool:
	var kamera = get_parent().get_node_or_null("Camera2D")
	if kamera == null:
		return false
	var sentuhan_kamera = kamera.get("touches")
	if typeof(sentuhan_kamera) == TYPE_DICTIONARY and (sentuhan_kamera as Dictionary).size() < 2:
		return false
	return bool(kamera.get("pinch_mode"))

# Release jari ditangkap di _input (sebelum fasa GUI) kerana butang HUD/Control
# boleh menelan event lepas bila jari dilepaskan di atasnya. Hanya jari yang
# sedang diikuti joystick yang dilepaskan; event tidak ditanda handled supaya
# UI tetap menerima sentuhan. Logik gerak/world kekal di _unhandled_input.
func _input(event: InputEvent) -> void:
	if not state_sekarang:
		return
	if _cubit_aktif():
		return

	if event is InputEventScreenTouch:
		_touch_device = true
		if event.pressed and not event.canceled:
			_tanda_tekan_fizikal()
			return
		_lepas_jari(event.index)
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tanda_tekan_fizikal()
			return
		if _touch_device:
			# Web/Safari: sentuhan lepas di atas Control/Button boleh sampai
			# sebagai tetikus tiruan sahaja. Reset joystick jika masih aktif.
			if event.device == InputEvent.DEVICE_ID_EMULATION and jari_joystick != -1:
				_lepas_jari(jari_joystick)
			return
		_lepas_jari(0)

## Mula memantau lepas fizikal. Status Input dibaca pada masa yang sama;
## ujian sintetik yang hanya guna push_input tidak menjejaskan sandaran ini.
func _tanda_tekan_fizikal() -> void:
	_pantau_lepas_fizikal = true
	_tekan_fizikal_dilihat = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## Jika butang/sentuhan fizikal sudah dilepas tetapi joystick masih aktif,
## reset semua sentuhan dan hentikan pemain. Ini menangani kes event lepas
## ditelan Control/Button HUD sebelum sampai ke StateMachine.
func _semak_lepas_fizikal() -> void:
	if not _pantau_lepas_fizikal:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_tekan_fizikal_dilihat = true
		return
	if not _tekan_fizikal_dilihat:
		return
	_pantau_lepas_fizikal = false
	_tekan_fizikal_dilihat = false
	var joystick_aktif: bool = jari_joystick != -1
	if state_sekarang != null and state_sekarang.get("joystick_active") != null:
		joystick_aktif = joystick_aktif or bool(state_sekarang.get("joystick_active"))
	if not joystick_aktif:
		return
	_kosongkan_semua_sentuhan()
	if get_parent() is CharacterBody2D:
		get_parent().velocity = Vector2.ZERO

func _lepas_jari(index: int) -> void:
	if not jari_tertekan.has(index) and jari_joystick != index:
		return
	jari_tertekan.erase(index)
	pusat_jari.erase(index)
	if jari_joystick == index:
		jari_joystick = -1
	if jari_tertekan.is_empty() and jari_joystick == -1:
		_pantau_lepas_fizikal = false
		_tekan_fizikal_dilihat = false
	if state_sekarang.has_method("lepaskan_sentuhan"):
		state_sekarang.lepaskan_sentuhan(index)
	elif state_sekarang.has_method("kosongkan_kawalan_sentuh"):
		state_sekarang.kosongkan_kawalan_sentuh()

# Guna _unhandled_input supaya sentuhan/klik pada UI (CanvasLayer/Control) tidak
# mencetuskan gerakan pemain (input UI diproses dahulu oleh fasa GUI).
func _unhandled_input(event: InputEvent) -> void:
	if not state_sekarang:
		return

	# Semasa mencubit untuk zoom, jangan gerakkan player.
	if _cubit_aktif():
		return

	# Web/Safari: peranti sentuh vs desktop. Bila sentuhan sebenar pernah
	# diterima, abaikan tetikus tiruan (emulate_mouse_from_touch) supaya ia
	# tidak ditukar jadi sentuhan maya tambahan. Desktop sebenar (tiada
	# sentuhan) tetap guna tetikus.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not _touch_device:
			_touch_device = true
			# Buang "jari" hantu indeks 0 dari tetikus tiruan yang sempat masuk.
			if jari_tertekan.has(0) and (not ("index" in event) or int(event.index) != 0):
				jari_tertekan.erase(0)
				pusat_jari.erase(0)
				if jari_joystick == 0:
					jari_joystick = -1
	elif (event is InputEventMouseButton or event is InputEventMouseMotion):
		if _touch_device:
			return

	# Mod plan BuildGrid (Floor/Wall/Door/Erase/Repair) guna klik kiri dan
	# herekan mouse untuk letak/tanda tile. Jangan tukar kepada sentuhan maya
	# atau tandakan handled, supaya event sampai ke BuildGrid seperti tap telefon.
	if BuildGrid.mod_aktif:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			return
		if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			return

	# Tap pada pintu/perabot ialah interaksi objek, bukan arahan bergerak.
	# Tanpa semakan ini, tap pada pintu turut menetapkan sasaran click-to-move
	# ke pintu, jadi pemain terbang semula ke pintu selepas teleport.
	if event is InputEventScreenTouch and event.pressed:
		if _titik_kena_objek_interaktif(event.position):
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _titik_kena_objek_interaktif(event.position):
			return

	var input_state := _input_sentuhan(event)
	# Heretan jari hantu (tiada rekod tekan) tidak diteruskan ke state.
	if not _rekod_sentuhan(input_state):
		return
	state_sekarang.kendalikan_input(input_state)
	if input_state != event:
		get_viewport().set_input_as_handled()

# Klik kiri + herek mouse ditukar jadi sentuhan maya (jari 0), jadi joystick
# sentuh sedia ada terus berfungsi tanpa ubah state lain.
func _input_sentuhan(event: InputEvent) -> InputEvent:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var sentuhan := InputEventScreenTouch.new()
		sentuhan.index = 0
		sentuhan.position = event.position
		sentuhan.pressed = event.pressed
		return sentuhan

	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var heret := InputEventScreenDrag.new()
		heret.index = 0
		heret.position = event.position
		heret.relative = event.relative
		return heret

	return event

# Simpan jari yang masih menekan skrin untuk state seterusnya.
# Pulangkan false bila event patut diabaikan (drag jari hantu).
func _rekod_sentuhan(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		# Sentuhan yang dibatalkan sistem (touchcancel pelayar) dikira lepas jari,
		# kalau tidak index itu kekal sebagai "jari" selama-lamanya.
		if event.pressed and not event.canceled:
			# Web/Safari: indeks sentuh boleh berubah atau event lepas hilang.
			# Jari terbaru ambil alih joystick; buang rekod lama supaya id hantu
			# tidak menyekat gerakan seterusnya.
			jari_tertekan.clear()
			pusat_jari.clear()
			jari_joystick = event.index
			jari_tertekan[event.index] = event.position
			pusat_jari[event.index] = event.position
		else:
			jari_tertekan.erase(event.index)
			pusat_jari.erase(event.index)
			if event.index == jari_joystick:
				jari_joystick = -1
	elif event is InputEventScreenDrag:
		# Abaikan drag untuk jari yang tiada rekod tekan (jari hantu).
		if not jari_tertekan.has(event.index):
			return false
		jari_tertekan[event.index] = event.position
	return true

# Adakah titik skrin ini terkena pintu atau perabot interaktif? Semakan guna
# physics point query kerana physics picking mungkin belum berjalan.
func _titik_kena_objek_interaktif(pos_skrin: Vector2) -> bool:
	var dunia: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos_skrin
	var params := PhysicsPointQueryParameters2D.new()
	params.position = dunia
	params.collide_with_areas = true
	params.collide_with_bodies = false
	for hasil in get_viewport().get_world_2d().direct_space_state.intersect_point(params, 16):
		var kolider := hasil.get("collider") as Node
		if kolider != null and _objek_interaktif(kolider):
			return true
	return false

func _objek_interaktif(nod: Node) -> bool:
	var semasa: Node = nod
	for _i in range(3):
		if semasa == null:
			return false
		if semasa.is_in_group("Pintu") or semasa.is_in_group("Furniture"):
			return true
		semasa = semasa.get_parent()
	return false

func _mouse_di_atas_ui() -> bool:
	# Jangan rampas klik yang sepatutnya pergi ke butang/panel UI
	var kawalan: Control = get_viewport().gui_get_hovered_control()
	return kawalan != null and kawalan.mouse_filter != Control.MOUSE_FILTER_IGNORE

func _physics_process(delta: float) -> void:
	_semak_lepas_fizikal()
	if state_sekarang:
		state_sekarang.kemas_kini_fizik(delta)
	else:
		print("AMARAN: Tiada state yang sedang aktif dalam State Machine!")

## Pindahkan arah hadap visual antara state tanpa pusingan sementara.
## SpriteBase menghadap bawah pada 0°, SpriteAngkasa menghadap atas pada 0°,
## jadi untuk arah hadap dunia yang sama, sprite baru perlu +180°.
func _selaraskan_putaran_state(state_lama: Node, state_baru: Node) -> void:
	if state_lama == null or state_baru == null or state_lama == state_baru:
		return
	var nama_lama := str(state_lama.name).to_lower()
	var nama_baru := str(state_baru.name).to_lower()
	var lama_angkasa := nama_lama.contains("angkasa")
	var baru_angkasa := nama_baru.contains("angkasa")
	if lama_angkasa == baru_angkasa:
		return
	var astro := get_parent()
	if astro == null:
		return
	var sumber := astro.get_node_or_null("SpriteAngkasa" if lama_angkasa else "SpriteBase") as Node2D
	var sasaran := astro.get_node_or_null("SpriteAngkasa" if baru_angkasa else "SpriteBase") as Node2D
	if sumber == null or sasaran == null:
		return
	sasaran.rotation = sumber.rotation + PI


func tukar_state(state_baru: Node) -> void:
	if state_baru == null:
		return
		
	if state_sekarang:
		# Sasaran click-to-move state lama dibawa ke state baru, supaya player
		# yang sedang terbang ke satu titik terus bergerak selepas bertukar.
		sasaran_lama_ada = "ada_target" in state_sekarang and bool(state_sekarang.ada_target)
		sasaran_lama_pos = state_sekarang.pos_target if sasaran_lama_ada else Vector2.ZERO
		_selaraskan_putaran_state(state_sekarang, state_baru)
		state_sekarang.keluar_state()
	
	state_sekarang = state_baru
	print("STATE BERJAYA DITUKAR KEPADA: ", state_baru.name)
	state_sekarang.masuk_state()
